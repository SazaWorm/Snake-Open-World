extends Node
## Проверка меню, настроек и поведения существ.

var failures := 0


func _ready() -> void:
	_run.call_deferred()


func _check(condition: bool, description: String) -> void:
	if condition:
		print("OK: ", description)
	else:
		failures += 1
		push_error(description)


func _run() -> void:
	var scene: Node = load("res://Scenes/EnvironmentTest.tscn").instantiate()
	get_tree().root.get_node("GameTuning").config_path = "res://.godot/smoke-tuning.cfg"
	scene.settings_path = "res://.godot/smoke-settings.cfg"
	add_child(scene)
	await get_tree().process_frame
	var ui = scene.get_node("GameUI")
	var mobs = scene.get_node("Mobs")
	var body = scene.get_node("Snake/Body")
	var head = scene.get_node("Snake/Head")
	_check(get_tree().paused and ui._menu.visible, "Main menu pauses world")
	scene.open_settings()
	_check(get_tree().paused and ui._settings.visible, "Settings opens")
	scene.change_setting("music", 0.2)
	scene.select_skin("violet")
	_check(is_equal_approx(scene.get_setting("music"), 0.2), "Volume setting applied")
	var skin_id: String = scene.skin_id
	scene.close_settings()
	_check(ui._menu.visible and scene.skin_id == skin_id, "Settings returns to menu")
	_check(FileAccess.file_exists(scene.settings_path), "Settings saved")
	scene.start_game()
	_check(not get_tree().paused and ui._hud.visible, "Start shows HUD")
	scene.set_game_paused(true)
	_check(get_tree().paused and ui._pause.visible, "Pause menu")
	scene.open_settings()
	scene.close_settings()
	_check(get_tree().paused and ui._pause.visible, "Settings returns to pause")
	scene.start_game()
	_check(mobs._mobs.size() == 6, "Six hostile creatures spawned")
	body.grow(2.0)
	for i in range(80):
		await get_tree().physics_frame
	var old_target: float = body.target_length
	var mob = mobs._mobs[0]
	mob.place_at(Vector2(head.global_position.x + 0.3, head.global_position.z), 0.0)
	for i in range(3):
		await get_tree().physics_frame
	_check(body.target_length < old_target, "Contact reduces length")
	_check(scene._invulnerability > 0.0, "Contact cooldown")
	var after_hit: float = body.target_length
	scene._on_mob_contact()
	_check(is_equal_approx(body.target_length, after_hit), "Repeated contact is ignored")
	print("Failures: ", failures)
	scene.queue_free()
	await get_tree().create_timer(0.4, true, false, true).timeout
	get_tree().quit(1 if failures > 0 else 0)
