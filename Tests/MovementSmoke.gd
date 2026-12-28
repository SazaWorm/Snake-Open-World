extends SceneTree
## Проверка запуска, управления, роста и паузы без игрового окна.

var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, description: String) -> void:
	if not condition:
		failures += 1
		push_error(description)
	else:
		print("OK: ", description)


func _run() -> void:
	var scene: Node = load("res://Scenes/Main.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	scene.start_game()
	await process_frame
	var snake = scene.get_node("Snake")
	var body = snake.get_node("Body")
	var head = snake.get_node("Head")
	var start: Vector3 = head.position
	_check(body.mesh != null, "Body mesh created")
	_check(scene.get_node("World/Terrain/Surface").mesh != null, "Terrain mesh created")
	_check(scene.get_node("World/Terrain/Collision").shape != null, "Terrain collision created")
	var boost_keys := InputMap.action_get_events("boost")
	_check(boost_keys.size() > 0 and boost_keys[0] is InputEventKey and boost_keys[0].keycode == KEY_SHIFT, "Shift binding")
	Input.action_press("move_forward")
	for i in range(45):
		await physics_frame
	_check(head.position.distance_to(start) > 1.0, "Forward movement")
	_check(scene.get_node("FollowCamera").global_position.distance_to(head.global_position) < 15.0, "Camera follows head")
	var initial_yaw: float = head.rotation.y
	Input.action_press("turn_left")
	Input.action_press("boost")
	for i in range(25):
		await physics_frame
	_check(absf(head.rotation.y - initial_yaw) > 0.2, "Steering")
	var initial_length: float = body.length
	body.grow(1.0)
	for i in range(45):
		await physics_frame
	_check(body.length > initial_length + 0.8, "Smooth growth")
	Input.action_release("move_forward")
	Input.action_release("turn_left")
	Input.action_release("boost")
	scene.set_game_paused(true)
	_check(paused, "Pause")
	scene.set_game_paused(false)
	_check(not paused, "Resume")
	print("Failures: ", failures)
	scene.free()
	OS.delay_msec(150)
	quit(1 if failures > 0 else 0)
