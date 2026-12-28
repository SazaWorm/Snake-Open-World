extends SceneTree

var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, label: String) -> void:
	if ok:
		print("OK: ", label)
	else:
		failures += 1
		push_error(label)

func _run() -> void:
	var world := Node3D.new()
	var tuning = root.get_node("GameTuning")
	root.add_child(world)
	var target := Node3D.new()
	world.add_child(target)
	target.position = Vector3(0, 5, 0)
	target.reset_physics_interpolation()
	var camera = load("res://Scripts/CameraController.gd").new()
	camera.target = target
	world.add_child(camera)
	camera.current = true
	for i in range(20):
		await process_frame
	var motion := InputEventMouseMotion.new()
	motion.screen_relative = Vector2(900, 1000)
	camera._dragging = true
	camera._input(motion)
	camera._dragging = false
	check(absf(camera._yaw) > 2.0 and is_equal_approx(camera._pitch, deg_to_rad(tuning.values.pitch_max)), "Orbit and upper pitch limit")
	motion.screen_relative = Vector2(-1800, -2000)
	camera._dragging = true
	camera._input(motion)
	camera._dragging = false
	check(is_equal_approx(camera._pitch, deg_to_rad(tuning.values.pitch_min)), "Lower pitch limit")
	var yaw: float = camera._yaw
	target.rotation.y = 2.0
	for i in range(30):
		await process_frame
	check(is_equal_approx(camera._yaw, yaw), "View remains independent of target heading")
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	for i in range(30):
		camera._unhandled_input(wheel)
	check(is_equal_approx(camera.distance, 4.0), "Zoom minimum")
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	for i in range(30):
		camera._unhandled_input(wheel)
	check(is_equal_approx(camera.distance, 15.0), "Zoom maximum")
	camera._yaw = 0.0
	camera._pitch = 0.54
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(5, 8, 0.5)
	shape.shape = box
	wall.add_child(shape)
	world.add_child(wall)
	wall.position = Vector3(0, 6, 4)
	for i in range(20):
		await physics_frame
	check(camera.global_position.z < 4.0, "Camera stays in front of obstruction")
	print("Failures: ", failures)
	world.queue_free()
	await process_frame
	quit(1 if failures else 0)
