extends Node
## Run res://Tests/SnakeSkinIntegrationTest.tscn -- [write|read].
## Settings are isolated from the player's files.

const Skins := preload("res://Scripts/SnakeSkins.gd")
const GameScene := preload("res://Scenes/EnvironmentTest.tscn")
const NPC := preload("res://Scenes/SnakeNpc.tscn")
const TEST_PATH := "res://.godot/skin_integration_settings.cfg"
var checks: Array[Dictionary] = []

func _ready() -> void:
	_run.call_deferred()

func check(ok: bool, description: String) -> void:
	checks.append({"passed": ok, "test": description})
	if ok:
		print("OK: ", description)
	else:
		push_error(description)

func _local_bounds(model: Node) -> AABB:
	var bounds := AABB()
	var first := true
	for child in model.find_children("*", "MeshInstance3D", true, false):
		var mesh := child as MeshInstance3D
		var transform := Transform3D.IDENTITY
		var current: Node = mesh
		while current != model:
			if current is Node3D:
				transform = (current as Node3D).transform * transform
			current = current.get_parent()
		var part: AABB = transform * mesh.get_aabb()
		bounds = part if first else bounds.merge(part)
		first = false
	return bounds

func _run() -> void:
	get_tree().root.get_node("GameTuning").config_path = "res://.godot/skin_integration_tuning.cfg"
	var args := OS.get_cmdline_user_args()
	var path := TEST_PATH
	if args.has("invalid") or args.has("legacy"):
		path = "res://.godot/skin_" + ("invalid" if args.has("invalid") else "legacy") + ".cfg"
		var fixture := ConfigFile.new()
		if args.has("invalid"):
			fixture.set_value("settings", "skin_id", "unknown_skin")
		else:
			fixture.set_value("settings", "color", 3)
		fixture.save(path)
	var game = GameScene.instantiate()
	game.settings_path = path
	add_child(game)
	# Audio is outside this test. Stop the ambient playback before rapid teardown.
	for child in game.get_node("Sound").get_children():
		if child is AudioStreamPlayer:
			child.stop()
			child.stream = null
	await get_tree().process_frame
	if args.has("read") or args.has("invalid") or args.has("legacy"):
		var expected := "emerald" if args.has("invalid") else "violet"
		check(game.skin_id == expected, "Выбор восстановлен при запуске: " + expected)
		check(game.get_node("GameUI")._skin_buttons[expected].button_pressed, "Восстановлено выделение")
		game.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
		await get_tree().create_timer(0.4, true, false, true).timeout
		_finish()
		return
	var config := ConfigFile.new()
	if FileAccess.file_exists(TEST_PATH):
		config.load(TEST_PATH)
	config.set_value("other", "sentinel", 42)
	config.save(TEST_PATH)
	var ui = game.get_node("GameUI")
	var initial_arena = game.get_node("SnakeArena")
	var last_id := ""
	var valid_spawns := true
	for npc in initial_arena.active.values():
		valid_spawns = valid_spawns and Skins.valid_id(npc.skin_id) == npc.skin_id and npc.skin_id != last_id
		last_id = npc.skin_id
	check(initial_arena.active.size() == 3 and valid_spawns, "Реальные NPC получили разные допустимые скины")
	game.open_settings()
	check(ui._settings.visible and ui._skin_buttons.size() == 8, "Восемь карточек в настройках")
	var start_pos: Vector2 = game.get_node("Snake")._position
	var start_length: float = game.get_node("Snake/Body").target_length
	game.food_count = 7
	var rng := RandomNumberGenerator.new()
	rng.seed = 312987
	var seen := {}
	var previous := ""
	var no_repeats := true
	for i in range(250):
		var id := Skins.pick(rng, previous)
		no_repeats = no_repeats and id != previous
		seen[id] = true
		previous = id
	check(no_repeats, "Последовательные скины различаются")
	check(seen.size() == 8, "Случайная выборка покрывает все восемь скинов")
	var reference_bounds := AABB()
	var have_bounds := false
	for item in Skins.ENTRIES:
		var id: String = item.id
		var full_path := "res://Assets/SnakeSkins/Models/Snake_%s.glb" % item.asset
		var full_scene := load(full_path) as PackedScene
		check(full_scene != null, "Полный GLB " + id)
		if full_scene != null:
			var full_model := full_scene.instantiate()
			var bounds := _local_bounds(full_model)
			if not have_bounds:
				reference_bounds = bounds
				have_bounds = true
			check(bounds.size.length() > 0.0 and bounds.size.distance_to(reference_bounds.size) < 0.001 and bounds.position.distance_to(reference_bounds.position) < 0.001, "Размеры и ориентация GLB " + id)
			var head := full_model.find_child("Snake_Head", true, false) as MeshInstance3D
			var body_preview := full_model.find_child("Snake_Curved_Preview", true, false) as MeshInstance3D
			check(head != null and body_preview != null, "Геометрия полного GLB " + id)
			if head != null and body_preview != null:
				var uv_ok := true
				var maps_ok := true
				for part in [head, body_preview]:
					for surface in range(part.mesh.get_surface_count()):
						var arrays: Array = part.mesh.surface_get_arrays(surface)
						uv_ok = uv_ok and arrays[Mesh.ARRAY_TEX_UV] != null and arrays[Mesh.ARRAY_NORMAL] != null
						var material: StandardMaterial3D = part.get_active_material(surface) as StandardMaterial3D
						maps_ok = maps_ok and material != null and material.albedo_texture != null and material.normal_texture != null and material.roughness_texture != null
				check(uv_ok, "UV и нормали полного GLB " + id)
				check(maps_ok, "Карты полного GLB " + id)
			full_model.free()
		var skin := Skins.resources(id)
		check(not skin.is_empty(), "Ресурсы " + id)
		if skin.is_empty():
			continue
		check(skin.body_mesh.get_surface_count() == 2 and skin.tail_mesh.get_surface_count() == 2, "Поверхности тела и хвоста " + id)
		for material in skin.body_materials:
			check(material.albedo_texture != null and material.normal_texture != null and material.roughness_texture != null, "Карты материала " + id)
		ui._skin_buttons[id].pressed.emit()
		check(game.skin_id == id and ui._skin_buttons[id].button_pressed, "Выбор в интерфейсе " + id)
		var body = game.get_node("Snake/Body")
		check(body._shader_mats[0].get_shader_parameter("skin_color") == skin.body_materials[0].albedo_texture, "Материал игрока " + id)
		check(game.get_node("Snake")._position == start_pos and is_equal_approx(body.target_length, start_length) and game.food_count == 7, "Прогресс сохранён " + id)
	game.select_skin("invalid")
	check(game.skin_id == "copper" and Skins.valid_id("invalid") == "emerald", "Некорректный идентификатор")
	game.select_skin("violet")
	config = ConfigFile.new()
	check(config.load(TEST_PATH) == OK and config.get_value("other", "sentinel", 0) == 42, "Другие настройки сохранены")
	game.close_settings()
	game.start_game()
	var arena = game.get_node("SnakeArena")
	arena.process_mode = Node.PROCESS_MODE_DISABLED
	var player = game.get_node("Snake")
	Input.action_press("move_forward")
	for tick in range(30):
		await get_tree().physics_frame
	Input.action_release("move_forward")
	game.set_game_paused(true)
	var moved_pos: Vector2 = player._position
	var moved_speed: float = player._speed
	var moved_length: float = player.get_node("Body").target_length
	var collected: int = game.food_count
	game.open_settings()
	ui._skin_buttons["azure"].pressed.emit()
	check(moved_pos.distance_to(start_pos) > 0.1, "Игрок двигался перед сменой скина")
	check(player._position == moved_pos and is_equal_approx(player._speed, moved_speed) and is_equal_approx(player.get_node("Body").target_length, moved_length) and game.food_count == collected, "Смена скина в паузе сохраняет движение и прогресс")
	ui._skin_buttons["violet"].pressed.emit()
	game.close_settings()
	game.start_game()
	var spawned: Array = []
	for i in range(8):
		var n = NPC.instantiate()
		arena.add_child(n)
		var id: String = Skins.ENTRIES[i].id
		n.setup(100 + i, Vector2(20 + i * 3, 20), 0.0, null, id)
		n._desired_turn = 0.8
		n._think = 100.0
		spawned.append(n)
		check(n.skin_id == id and n.get_node("Head/Visual/Model/Snake_Head") != null, "Создан NPC " + id)
	var start := Time.get_ticks_usec()
	for tick in range(30):
		for n in spawned:
			n.advance(1.0 / 60.0)
	var elapsed := float(Time.get_ticks_usec() - start) / 1000.0
	print("SKIN_BENCH 8 NPC, 30 ticks ms: ", elapsed)
	var references: Array[WeakRef] = []
	for i in range(8):
		var n = spawned[i]
		check(n.skin_id == Skins.ENTRIES[i].id and n.snapshot().body.size() == 14 and n.position_xz.distance_to(Vector2(20 + i * 3, 20)) > 0.5, "Движение и стабильный скин NPC " + str(i))
		references.append(weakref(n))
		n.die()
		check(not n.alive and not n.visible, "Смерть NPC " + str(i))
		n.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	for i in range(references.size()):
		check(references[i].get_ref() == null, "Удаление NPC " + str(i))
	game.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().create_timer(0.4, true, false, true).timeout
	_finish()

func _finish() -> void:
	var failed := 0
	for result in checks:
		if not result.passed:
			failed += 1
	var file := FileAccess.open("res://.godot/skin_integration_results.json", FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify({"checks": checks, "failed": failed}, "\t"))
	print("SKIN_TEST complete, checks=", checks.size(), " failed=", failed)
	get_tree().quit(1 if failed else 0)
