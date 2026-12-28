extends Node

func _ready() -> void:
	run.call_deferred()

func run() -> void:
	var game = load("res://Scenes/EnvironmentTest.tscn").instantiate()
	add_child(game)
	game.start_game()
	game.get_node("GameUI").visible = false
	var camera: Camera3D = game.get_node("FollowCamera")
	camera.set_process(false)
	camera.global_position = Vector3(19, 13, 26)
	camera.look_at(Vector3(-12, 3, -35))
	for i in range(40):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://Assets/Previews/world_overhaul.png")
	game.queue_free()
	await get_tree().create_timer(0.5).timeout
	OS.delay_msec(250)
	get_tree().quit()
