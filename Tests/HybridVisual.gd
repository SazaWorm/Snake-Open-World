extends SceneTree

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	var snake = load("res://Scenes/SnakeHybrid.tscn").instantiate()
	stage.add_child(snake)
	snake.get_node("Head/Visual").advance_animation(0.74, 0.0, 0.0, 0.0)
	var camera := Camera3D.new()
	stage.add_child(camera)
	camera.position = Vector3(1.9, 1.35, -1.3)
	camera.look_at(Vector3(0, 0.48, 0.7))
	camera.current = true
	var light := DirectionalLight3D.new()
	stage.add_child(light)
	light.rotation_degrees = Vector3(-55, -35, 0)
	light.light_energy = 1.5
	var env := WorldEnvironment.new()
	var settings := Environment.new()
	settings.background_mode = Environment.BG_COLOR
	settings.background_color = Color(0.09, 0.12, 0.14)
	settings.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	settings.ambient_light_color = Color(0.8, 0.85, 1.0)
	settings.ambient_light_energy = 0.7
	env.environment = settings
	stage.add_child(env)
	for i in range(12):
		await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var error := image.save_png("res://Assets/Previews/Snake/hybrid_godot.png")
	print("Preview save: ", error_string(error))
	stage.queue_free()
	quit(0 if error == OK else 1)
