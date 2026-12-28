extends SceneTree

var failures := 0

func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
	else:
		print("OK: ", message)


func _run() -> void:
	var scene = load("res://Scenes/MainHybrid.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	scene.start_game()
	await process_frame
	var snake = scene.get_node("Snake")
	var body = snake.get_node("Body")
	var head = snake.get_node("Head")
	check(body.mesh != null and body.mesh.get_surface_count() == 2, "Two body surfaces")
	if body.mesh != null:
		var arrays: Array = body.mesh.surface_get_arrays(0)
		check(arrays[Mesh.ARRAY_VERTEX].size() > 1000, "Deformed vertices present")
		check(arrays[Mesh.ARRAY_TEX_UV].size() == arrays[Mesh.ARRAY_VERTEX].size(), "UVs present")
	var started := Time.get_ticks_usec()
	for i in range(10):
		body._rebuild()
	print("Initial rebuild average ms: ", (Time.get_ticks_usec() - started) / 10000.0)
	var start: Vector3 = head.position
	Input.action_press("move_forward")
	Input.action_press("turn_left")
	for i in range(45):
		await physics_frame
	Input.action_release("move_forward")
	Input.action_release("turn_left")
	check(head.position.distance_to(start) > 0.5, "Movement and turn")
	var previous: float = body.length
	body.grow(25.0)
	for i in range(90):
		await physics_frame
	check(body.length > previous + 1.0, "Growth while stationary")
	check(body._trail.size() * 0.14 > body.target_length, "Trail reserve after rapid growth")
	body.record(head.position, 20.0)
	check(is_equal_approx(body.length, body.target_length), "Full stationary growth")
	check(body._frames()[-1].origin.distance_to(head.position) > 15.0, "Tail remains extended")
	body.shrink(1.2)
	check(body.target_length < 30.4, "Shrink target")
	scene.set_game_paused(true)
	check(paused, "Pause")
	scene.set_game_paused(false)
	check(not paused, "Resume")
	print("Failures: ", failures)
	scene.free()
	await create_timer(0.3).timeout
	quit(1 if failures else 0)
