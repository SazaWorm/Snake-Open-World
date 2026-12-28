extends Node

func _ready() -> void:
	run.call_deferred()

func run() -> void:
	var game = load("res://Scenes/EnvironmentTest.tscn").instantiate()
	add_child(game)
	game.start_game()
	game.get_node("GameUI").visible = false
	var camera = game.get_node("FollowCamera")
	camera._yaw = 2.2
	camera._pitch = 0.25
	GameTuning.set_value("camera_min", 0.58)
	GameTuning.set_value("distance", 0.58)
	for i in range(90):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://Assets/Previews/close_camera.png")
	var key := InputEventKey.new()
	key.keycode = KEY_F3
	key.pressed = true
	game.get_node("CollisionOverlay")._input(key)
	for i in range(20):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://Assets/Previews/collision_overlay.png")
	game.queue_free()
	await get_tree().create_timer(0.5).timeout
	get_tree().quit()
