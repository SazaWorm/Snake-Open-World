extends Node

var failures := 0

func _ready() -> void:
	_run.call_deferred()

func check(ok: bool, label: String) -> void:
	if ok:
		print("OK: ", label)
	else:
		failures += 1
		push_error(label)

func _run() -> void:
	var game = load("res://Scenes/EnvironmentTest.tscn").instantiate()
	add_child(game)
	game.start_game()
	var panel = game.get_node("TemporaryTuningPanel")
	var key := InputEventKey.new()
	key.keycode = KEY_F1
	key.pressed = true
	panel._input(key)
	check(panel.visible, "F1 opens panel")
	panel._controls.speed[0].value = 6.0
	check(is_equal_approx(GameTuning.values.speed, 6.0), "Slider updates live configuration")
	GameTuning.set_value("sun_energy", 1.5)
	check(is_equal_approx(game.get_node("World/Sun").light_energy, 1.5), "Lighting updates live")
	GameTuning.set_value("plant_density", 0.5)
	var batch: MultiMesh = game.get_node("World/Decorations")._plant_batches[0]
	check(batch.visible_instance_count == roundi(batch.instance_count * 0.5), "Plant density updates")
	GameTuning.set_value("distance", 12.0)
	check(is_equal_approx(game.get_node("FollowCamera").distance, 12.0), "Camera distance updates")
	GameTuning.set_value("min_speed", 5.0)
	GameTuning.set_value("max_speed", 1.0)
	check(GameTuning.values.max_speed >= GameTuning.values.min_speed, "Invalid speed range constrained")
	GameTuning.set_value("speed", NAN)
	check(is_finite(GameTuning.values.speed), "Invalid values rejected")
	var previous_path: String = GameTuning.config_path
	GameTuning.config_path = "user://admin_smoke.cfg"
	check(GameTuning.save() == OK, "Configuration saved")
	var config := ConfigFile.new()
	check(config.load(GameTuning.config_path) == OK and is_equal_approx(float(config.get_value("values", "speed")), float(GameTuning.values.speed)), "Saved values read back")
	var reloaded = load("res://Scripts/GameTuning.gd").new()
	reloaded.config_path = GameTuning.config_path
	add_child(reloaded)
	check(is_equal_approx(float(reloaded.values.speed), float(GameTuning.values.speed)), "Configuration restored by a new service")
	reloaded.queue_free()
	panel._input(key)
	check(not panel.visible, "F1 closes panel")
	panel.queue_free()
	await get_tree().process_frame
	GameTuning.set_value("max_speed", 8.0)
	GameTuning.set_value("speed", 5.5)
	Input.action_press("move_forward")
	for i in range(35):
		await get_tree().physics_frame
	Input.action_release("move_forward")
	check(game.get_node("Snake")._speed > 0.0 and is_equal_approx(GameTuning.values.speed, 5.5), "Game runs without panel")
	check(game.get_node("Snake/Head/Visual").get_node_or_null("Accessories") == null, "Head accessories removed")
	GameTuning.config_path = previous_path
	GameTuning.reset()
	game.queue_free()
	await get_tree().create_timer(0.5).timeout
	print("Failures: ", failures)
	get_tree().quit(1 if failures else 0)
