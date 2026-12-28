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
	var snake = load("res://Scenes/SnakeHybrid.tscn").instantiate()
	root.add_child(snake)
	var body = snake.get_node("Body")
	var head = snake.get_node("Head")
	var source: Mesh = body.mesh
	var start: Vector3 = head.position
	var moved := start + Vector3(0.0, 0.0, -0.2)
	body.record(moved, 1.0 / 60.0)
	var image: Image = body._frame_texture.get_image()
	var pixel := image.get_pixel(0, 0)
	check(Vector3(pixel.r, pixel.g, pixel.b).distance_to(moved) < 0.001, "Current trajectory starts at head")
	check(body.mesh == source, "Movement reuses source geometry")
	check(body._shader_mats[0].get_shader_parameter("previous_frames") != body._frame_texture, "Previous trajectory retained")
	body.record(moved, 1.0 / 60.0)
	check(body._shader_mats[0].get_shader_parameter("previous_frames") == body._frame_texture, "Stationary trajectories settle")
	body.grow(2.0)
	body.record(moved, 2.0)
	check(body.length > 7.0 and body.mesh != source, "Growth updates module count")
	check(body.custom_aabb.has_point(moved), "Deformed body has valid bounds")
	body.length = 60.0
	body.target_length = 60.0
	var started := Time.get_ticks_usec()
	body.initialize(moved)
	print("60-unit source mesh initialization ms: ", (Time.get_ticks_usec() - started) / 1000.0)
	snake.queue_free()
	await create_timer(0.3).timeout
	print("Failures: ", failures)
	quit(1 if failures else 0)
