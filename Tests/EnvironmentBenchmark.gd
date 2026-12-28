extends SceneTree
## Run with a renderer to measure the assembled scene on the current machine.

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var scene = load("res://Scenes/EnvironmentTest.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	scene.start_game()
	for i in range(60):
		await process_frame
	var times: Array[float] = []
	var draws := 0.0
	var triangles := 0.0
	Input.action_press("move_forward")
	var previous := Time.get_ticks_usec()
	var head = scene.get_node("Snake/Head")
	var decor = scene.get_node("World/Decorations")
	var travel := 0.0
	var last_position: Vector3 = head.position
	var avoid := 0.0
	for i in range(300):
		await process_frame
		var now := Time.get_ticks_usec()
		var elapsed := (now - previous) / 1000000.0
		times.append(elapsed * 1000.0)
		previous = now
		travel += last_position.distance_to(head.position)
		last_position = head.position
		var forward := Vector2(-sin(head.rotation.y), -cos(head.rotation.y))
		var p := Vector2(head.position.x, head.position.z)
		if avoid <= 0 and not decor.is_clear(p + forward * 1.8, .5):
			avoid = .9
		avoid = maxf(0.0, avoid - elapsed)
		if avoid > 0:
			Input.action_press("turn_left")
		else:
			Input.action_release("turn_left")
		draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		triangles += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	Input.action_release("move_forward")
	Input.action_release("turn_left")
	times.sort()
	var total := 0.0
	for t in times:
		total += t
	print("BENCHMARK ", JSON.stringify({"renderer": RenderingServer.get_current_rendering_method(),
		"frames": times.size(), "travel_m": travel, "mean_ms": total / times.size(), "p95_ms": times[284],
		"mean_draw_calls": draws / times.size(), "mean_primitives": triangles / times.size()}))
	await RenderingServer.frame_post_draw
	var error := root.get_texture().get_image().save_png("res://Assets/Previews/Environment/Environment_gameplay.png")
	print("Screenshot: ", error_string(error))
	scene.free()
	await create_timer(.3).timeout
	quit()
