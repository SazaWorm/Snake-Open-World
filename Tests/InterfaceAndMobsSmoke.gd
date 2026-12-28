extends SceneTree
## Проверка меню, настроек и поведения существ.

var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, description: String) -> void:
	if condition:
		print("OK: ", description)
	else:
		failures += 1
		push_error(description)


func _run() -> void:
	var scene: Node = load("res://Scenes/EnvironmentTest.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	scene.settings_path = "res://.godot/smoke-settings.cfg"
	await process_frame
	var ui = scene.get_node("GameUI")
	var mobs = scene.get_node("Mobs")
	var body = scene.get_node("Snake/Body")
	var head = scene.get_node("Snake/Head")
	_check(paused and ui._menu.visible, "Main menu pauses world")
	scene.open_settings()
	_check(paused and ui._settings.visible, "Settings opens")
	scene.change_setting("music", 0.2)
	scene.next_color()
	_check(is_equal_approx(scene.get_setting("music"), 0.2), "Volume setting applied")
	var color_index: int = scene.color_index
	scene.close_settings()
	_check(ui._menu.visible and scene.color_index == color_index, "Settings returns to menu")
	_check(FileAccess.file_exists(scene.settings_path), "Settings saved")
	scene.start_game()
	_check(not paused and ui._hud.visible, "Start shows HUD")
	scene.set_game_paused(true)
	_check(paused and ui._pause.visible, "Pause menu")
	scene.open_settings()
	scene.close_settings()
	_check(paused and ui._pause.visible, "Settings returns to pause")
	scene.start_game()
	_check(mobs._mobs.size() == 6, "Six hostile creatures spawned")
	body.grow(2.0)
	for i in range(80):
		await physics_frame
	var old_target: float = body.target_length
	var mob = mobs._mobs[0]
	mob.place_at(Vector2(head.global_position.x + 0.3, head.global_position.z), 0.0)
	for i in range(3):
		await physics_frame
	_check(body.target_length < old_target, "Contact reduces length")
	_check(scene._invulnerability > 0.0, "Contact cooldown")
	var after_hit: float = body.target_length
	scene._on_mob_contact()
	_check(is_equal_approx(body.target_length, after_hit), "Repeated contact is ignored")
	print("Failures: ", failures)
	scene.free()
	OS.delay_msec(150)
	quit(1 if failures > 0 else 0)
