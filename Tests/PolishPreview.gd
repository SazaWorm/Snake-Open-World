extends SceneTree
## Fixed views for checking lighting and skin in a rendered window.

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var game = load("res://Scenes/EnvironmentTest.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	game.start_game()
	var camera: Camera3D = game.get_node("FollowCamera")
	camera.set_process(false)
	var folder := ProjectSettings.globalize_path("res://Assets/Previews/Polish")
	DirAccess.make_dir_recursive_absolute(folder)
	for view in ["gameplay", "snake", "landscape", "sparse", "dense"]:
		if view == "gameplay":
			camera.global_position = Vector3(0, 6.5, 9.5)
			camera.look_at(Vector3(0, 0.6, -1))
		elif view == "snake":
			game.get_node("GameUI").visible = false
			camera.global_position = Vector3(3.0, 1.5, -2.8)
			camera.look_at(Vector3(0, 0.7, 1.0))
		elif view == "landscape":
			camera.global_position = Vector3(5, 3.2, 10)
			camera.look_at(Vector3(-3, 2.3, -12))
		else:
			var snake = game.get_node("Snake")
			snake._position = Vector2(-20, -20) if view == "sparse" else Vector2(0, 40)
			snake._yaw = 0.0
			snake._update_head()
			snake.head.reset_physics_interpolation()
			snake.get_node("Body").initialize(snake.head.position)
			var center: Vector3 = snake.head.global_position
			camera.global_position = center + Vector3(3, 3.3, 7)
			camera.look_at(center + Vector3(0, 0.3, -5))
		for i in range(45):
			await process_frame
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		print(view, " screenshot: ", image.save_png(folder.path_join(view + ".png")))
	game.queue_free()
	await create_timer(0.5).timeout
	quit()
