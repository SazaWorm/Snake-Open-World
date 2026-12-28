extends SceneTree

var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, message: String) -> void:
	if ok:
		print("OK: ", message)
	else:
		failures += 1
		push_error(message)

func _run() -> void:
	var main_path: String = ProjectSettings.get_setting("application/run/main_scene")
	check(main_path == "res://Scenes/EnvironmentTest.tscn", "Updated startup scene")
	check(ResourceLoader.exists("res://Scenes/Main.tscn"), "Original scene preserved")
	var game = load(main_path).instantiate()
	root.get_node("GameTuning").config_path = "user://release_smoke_tuning.cfg"
	root.add_child(game)
	current_scene = game
	game.settings_path = "user://release_smoke_settings.cfg"
	check(game.state == game.State.MENU and paused, "Startup menu")
	game.open_settings()
	check(game.state == game.State.SETTINGS, "Settings open")
	game.change_setting("music", 0.25)
	check(is_equal_approx(game.get_setting("music"), 0.25), "Music volume setting")
	game.close_settings()
	check(FileAccess.file_exists(game.settings_path), "Settings saved")
	var saved := ConfigFile.new()
	var loaded := saved.load("user://release_smoke_tuning.cfg")
	check(loaded == OK and is_equal_approx(float(saved.get_value("values", "music", 0.0)), 0.25), "Saved music level persists")
	var sound = game.get_node("Sound")
	check(is_equal_approx(sound._music.volume_db, linear_to_db(0.25)), "Music volume")
	game.start_game()
	check(game.state == game.State.PLAYING and not paused, "Game starts")
	game.set_game_paused(true)
	game.return_to_menu()
	for i in range(5):
		await process_frame
	check(is_instance_valid(current_scene) and current_scene.scene_file_path == main_path and current_scene.state == current_scene.State.MENU, "Return to updated menu")
	print("Failures: ", failures)
	if is_instance_valid(current_scene):
		current_scene.queue_free()
	await create_timer(0.5).timeout
	quit(1 if failures else 0)
