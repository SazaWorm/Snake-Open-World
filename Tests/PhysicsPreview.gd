extends Node

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	var game = load("res://Scenes/EnvironmentTest.tscn").instantiate()
	add_child(game)
	game.start_game()
	game.get_node("GameUI").visible = false
	var snake = game.get_node("Snake")
	var camera: Camera3D = game.get_node("FollowCamera")
	camera.set_process(false)
	for i in range(35):
		await get_tree().process_frame
	var head: Node3D = snake.head
	camera.global_position = head.global_position + Vector3(1.35, 0.85, -0.85)
	camera.look_at(head.global_position + Vector3.UP * 0.3)
	snake._on_rammed("wood", "wood")
	await get_tree().physics_frame
	await get_tree().physics_frame
	await RenderingServer.frame_post_draw
	print("Stun preview ", get_viewport().get_texture().get_image().save_png("res://Assets/Previews/stun.png"))
	game.queue_free()
	await get_tree().create_timer(0.5).timeout
	get_tree().quit()
