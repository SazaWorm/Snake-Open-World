extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var game = load("res://Scenes/EnvironmentTest.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	game.start_game()
	var body = game.get_node("Snake/Body")
	body.grow(6.0)
	Input.action_press("move_forward")
	Input.action_press("turn_left")
	for i in range(55):
		await physics_frame
	Input.action_release("turn_left")
	for i in range(45):
		await physics_frame
	Input.action_press("turn_right")
	for i in range(35):
		await physics_frame
	Input.action_release("turn_right")
	Input.action_release("move_forward")
	var frames: Array[Transform3D] = body._frames()
	var center: Vector3 = frames[frames.size() / 2].origin
	var camera: Camera3D = game.get_node("FollowCamera")
	camera.set_process(false)
	game.get_node("GameUI").visible = false
	camera.global_position = center + Vector3(5, 3.3, 5)
	camera.look_at(center)
	for i in range(3):
		await process_frame
	await RenderingServer.frame_post_draw
	var path := ProjectSettings.globalize_path("res://Assets/Previews/Polish/motion.png")
	print("Motion screenshot: ", root.get_texture().get_image().save_png(path))
	game.queue_free()
	await create_timer(0.5).timeout
	quit()
