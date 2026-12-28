extends Node

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	var game = load("res://Scenes/EnvironmentTest.tscn").instantiate()
	add_child(game)
	game.start_game()
	var camera: Camera3D = game.get_node("FollowCamera")
	camera.set_process(false)
	var head: Node3D = game.get_node("Snake/Head")
	var folder := ProjectSettings.globalize_path("res://Assets/Previews/Admin")
	DirAccess.make_dir_recursive_absolute(folder)
	game.get_node("GameUI").visible = false
	for i in range(45):
		await get_tree().process_frame
	camera.global_position = head.global_position + Vector3(2.2, 0.9, 1.1)
	camera.look_at(head.global_position + Vector3(0, 0, 0.12))
	await RenderingServer.frame_post_draw
	print("Head: ", get_viewport().get_texture().get_image().save_png(folder.path_join("head.png")))
	Input.action_press("move_forward")
	Input.action_press("turn_left")
	for i in range(65):
		await get_tree().physics_frame
	Input.action_release("turn_left")
	Input.action_release("move_forward")
	camera.global_position = head.global_position + Vector3(3.2, 1.4, 1.4)
	camera.look_at(head.global_position + Vector3(0, 0, 0.2))
	await RenderingServer.frame_post_draw
	print("Movement: ", get_viewport().get_texture().get_image().save_png(folder.path_join("moving_head.png")))
	game.get_node("GameUI").visible = true
	game.get_node("TemporaryTuningPanel").visible = true
	camera.set_process(true)
	for i in range(30):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	print("Panel: ", get_viewport().get_texture().get_image().save_png(folder.path_join("panel.png")))
	game.queue_free()
	await get_tree().create_timer(0.5).timeout
	get_tree().quit()
