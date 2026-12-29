extends Node3D
## Graphical Godot viewport captures. Run this scene without --headless.

const Skins := preload("res://Scripts/SnakeSkins.gd")
const GameScene := preload("res://Scenes/EnvironmentTest.tscn")
const NPC := preload("res://Scenes/SnakeNpc.tscn")
const Terrain := preload("res://Scripts/Terrain.gd")
const OUT := "res://Tests/SnakeSkinScreenshots"
var camera: Camera3D
var stage: Node3D
var game
var measurements: Array = []

func _ready() -> void:
	_run.call_deferred()

func _bounds(node: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for child in node.find_children("*", "MeshInstance3D", true, false):
		var mesh := child as MeshInstance3D
		var bounds: AABB = mesh.global_transform * mesh.get_aabb()
		box = bounds if first else box.merge(bounds)
		first = false
	return box

func _capture(filename: String) -> void:
	for i in range(10):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var error := image.save_png(OUT + "/" + filename + ".png")
	print("SKIN_CAPTURE ", filename, " ", error_string(error), " ", image.get_size())

func _camera_at(position: Vector3, target: Vector3, up := Vector3.UP) -> void:
	camera.global_position = position
	camera.look_at(target, up)
	camera.current = true

func _gallery() -> void:
	stage = Node3D.new()
	add_child(stage)
	var env := WorldEnvironment.new()
	var world := Environment.new()
	world.background_mode = Environment.BG_COLOR
	world.background_color = Color(0.055, 0.085, 0.10)
	world.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.ambient_light_color = Color(0.72, 0.82, 0.88)
	world.ambient_light_energy = 0.8
	env.environment = world
	stage.add_child(env)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-55, -35, 0)
	light.light_energy = 1.5
	light.shadow_enabled = true
	stage.add_child(light)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-30, 145, 0)
	fill.light_energy = 0.5
	fill.light_color = Color(0.69, 0.83, 1.0)
	stage.add_child(fill)
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(28, 13)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.10, 0.15, 0.17)
	material.roughness = 0.88
	plane.material = material
	floor_mesh.mesh = plane
	stage.add_child(floor_mesh)
	for i in range(Skins.ENTRIES.size()):
		var item: Dictionary = Skins.ENTRIES[i]
		var path := "res://Assets/SnakeSkins/Models/Snake_%s.glb" % item.asset
		var model := (load(path) as PackedScene).instantiate() as Node3D
		stage.add_child(model)
		var box := _bounds(model)
		if box.size.z > box.size.x:
			model.rotation.y = PI / 2.0
		box = _bounds(model)
		var factor := 4.55 / maxf(box.size.x, box.size.z)
		model.scale = Vector3.ONE * factor
		box = _bounds(model)
		var x := (float(i % 4) - 1.5) * 5.35
		var z := (float(i / 4) - 0.5) * 5.3
		model.position += Vector3(x - box.get_center().x, 0.025 - box.position.y, z - box.get_center().z)
		var label := Label3D.new()
		label.text = item.name
		label.font_size = 38
		label.pixel_size = 0.008
		label.modulate = Color(0.92, 0.96, 0.88)
		label.rotation.x = -PI / 2.0
		label.position = Vector3(x, 0.04, z - 1.55)
		stage.add_child(label)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 14.2
	_camera_at(Vector3(0, 22, 0.001), Vector3.ZERO, Vector3.FORWARD)

func _sample_frames(label: String) -> void:
	for i in range(15):
		await get_tree().process_frame
	var start := Time.get_ticks_usec()
	var minimum := 1000
	var maximum := 0
	for i in range(180):
		await RenderingServer.frame_post_draw
		var count: int = game.get_node("SnakeArena").active.size()
		minimum = mini(minimum, count)
		maximum = maxi(maximum, count)
	var seconds := float(Time.get_ticks_usec() - start) / 1000000.0
	var sample := {
		"scene": label, "frames": 180, "seconds": seconds,
		"fps": 180.0 / maxf(seconds, 0.0001),
		"active_npcs_min": minimum, "active_npcs_max": maximum,
		"static_bytes": Performance.get_monitor(Performance.MEMORY_STATIC),
		"video_bytes": Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)
	}
	measurements.append(sample)
	print("SKIN_RENDER_BENCH ", JSON.stringify(sample))

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	camera = Camera3D.new()
	add_child(camera)
	_gallery()
	await _capture("01_all_eight_godot")
	stage.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().root.get_node("GameTuning").config_path = "res://.godot/skin_visual_tuning.cfg"
	var load_start := Time.get_ticks_usec()
	game = GameScene.instantiate()
	game.settings_path = "res://.godot/skin_visual_settings.cfg"
	add_child(game)
	measurements.append({"scene": "world initialization", "milliseconds": float(Time.get_ticks_usec() - load_start) / 1000.0})
	game.start_game()
	await _sample_frames("3 autonomous NPC + world")
	var arena = game.get_node("SnakeArena")
	for id in range(5, 20):
		if arena.active.size() >= 8:
			break
		arena._spawn(id)
	await _sample_frames("8 autonomous NPC + world")
	game.get_node("FollowCamera").process_mode = Node.PROCESS_MODE_DISABLED
	game.get_node("GameUI").visible = false
	arena.process_mode = Node.PROCESS_MODE_DISABLED
	for npc in arena.active.values():
		npc.visible = false
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.fov = 49
	var player = game.get_node("Snake")
	var center: Vector3 = player.get_node("Head").global_position
	var aim := center + Vector3(0, 0, 1.9)
	_camera_at(aim + Vector3(4.4, 2.2, -4.3), aim)
	for item in Skins.ENTRIES:
		game.select_skin(item.id)
		await _capture("player_" + str(item.id))
	game.select_skin("violet")
	game.get_node("GameUI").visible = true
	game.set_game_paused(true)
	game.open_settings()
	await _capture("02_skin_settings")
	game.close_settings()
	game.start_game()
	game.get_node("GameUI").visible = false
	player.visible = false
	var decor = game.get_node("World/Decorations")
	var origin := Vector2.ZERO
	var found := false
	for x in range(-20, 21, 4):
		for z in range(-20, 21, 4):
			var clear := true
			for dx in [-3.0, 0.0, 3.0]:
				for dz in range(-2, 11):
					if not decor.head_overlaps(Vector2(x + dx, z + dz), 0.0, 0.0).is_empty():
						clear = false
			if clear and not found:
				origin = Vector2(x, z)
				found = true
	var staged: Array = []
	for i in range(8):
		var npc = NPC.instantiate()
		game.get_node("SnakeArena").add_child(npc)
		var pos := origin + Vector2((float(i % 3) - 1.0) * 3.0, float(i / 3) * 10.0)
		npc.setup(200 + i, pos, 0.0, null, Skins.ENTRIES[i].id)
		for j in range(npc._trail.size()):
			var d: float = float(j) * npc.TRAIL_STEP
			var point: Vector3 = npc._trail[j]
			point.x += sin(d * 0.8) * 0.85 * smoothstep(0.0, 1.8, d)
			point.y = Terrain.height_at(point.x, point.z) + 0.25
			npc._trail[j] = point
		npc._update_parts()
		# These specimens are held in place for the screenshot.
		for material in npc._render_body._shader_mats:
			material.set_shader_parameter("previous_frames", npc._render_body._frame_texture)
			material.set_shader_parameter("previous_count", npc._render_body._frame_count)
		npc.visible = i < 3
		staged.append(npc)
	# Frame the first three in the real game world.
	var target := Vector3(origin.x, Terrain.height_at(origin.x, origin.y + 4), origin.y + 4)
	_camera_at(target + Vector3(7.5, 8.5, -8.0), target)
	await _capture("03_npcs_in_world")
	for npc in staged:
		npc.visible = true
	var file := FileAccess.open(OUT + "/render_measurements.json", FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(measurements, "\t"))
	print("SKIN_VISUAL_AUDIT complete, clear area=", found)
	get_tree().quit()
