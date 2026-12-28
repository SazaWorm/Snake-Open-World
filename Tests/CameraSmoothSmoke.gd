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
	var game = load("res://Scenes/EnvironmentTest.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	game.start_game()
	var camera: Camera3D = game.get_node("FollowCamera")
	var head: Node3D = game.get_node("Snake/Head")
	check(camera.physics_interpolation_mode == Node.PHYSICS_INTERPOLATION_MODE_OFF, "Camera has no second interpolation")
	Input.action_press("move_forward")
	for i in range(35):
		await process_frame
	var previous := camera.global_position
	var max_step := 0.0
	var min_step := INF
	for i in range(45):
		await process_frame
		var step := previous.distance_to(camera.global_position)
		max_step = maxf(max_step, step)
		min_step = minf(min_step, step)
		previous = camera.global_position
	check(max_step < 0.15 and min_step > 0.001, "Straight motion has small continuous camera steps")
	Input.action_press("turn_left")
	Input.action_press("boost")
	var max_angle := 0.0
	var old_basis := camera.global_basis
	for i in range(65):
		await process_frame
		max_angle = maxf(max_angle, old_basis.get_rotation_quaternion().angle_to(camera.global_basis.get_rotation_quaternion()))
		old_basis = camera.global_basis
	check(max_angle < 0.08, "Turn and boost keep camera rotation continuous")
	Input.action_release("turn_left")
	Input.action_release("boost")
	Input.action_release("move_forward")
	# Releasing boost decelerates at 4.5 units per second squared.
	for i in range(400):
		await process_frame
	previous = camera.global_position
	for i in range(30):
		await process_frame
	check(previous.distance_to(camera.global_position) < 0.03, "Camera settles after stopping")
	check(head.global_position.is_finite(), "Head transform remains valid")
	print("Camera max straight step: ", max_step, ", min: ", min_step, ", max turn angle: ", max_angle)
	print("Failures: ", failures)
	game.queue_free()
	await create_timer(0.5).timeout
	quit(1 if failures else 0)
