extends SceneTree
## Renders a small selection of standalone imported assets.

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	var assets := [
		["Trees/oak_01", Vector3(-4, 0, 0)],
		["Trees/pine_01", Vector3(1, 0, -1)],
		["Rocks/boulder_01", Vector3(4, 0, 1)],
		["Vegetation/fern_01", Vector3(-2, 0, 2)],
		["Vegetation/poppy_01", Vector3(-1, 0, 2.5)],
		["Props/barrel_01", Vector3(2.3, 0, 2.8)]]
	for asset in assets:
		var packed: PackedScene = load("res://Assets/Models/Environment/" + asset[0] + ".glb")
		var obj := packed.instantiate() as Node3D
		stage.add_child(obj)
		obj.position = asset[1]
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(50, 50)
	var floor_node := MeshInstance3D.new()
	floor_node.mesh = floor_mesh
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color(0.20, 0.25, 0.21)
	floor_node.material_override = floor_mat
	stage.add_child(floor_node)
	var camera := Camera3D.new()
	stage.add_child(camera)
	camera.position = Vector3(6, 5.5, 9.5)
	camera.fov = 50
	camera.look_at(Vector3(0, 2, 0))
	camera.current = true
	var light := DirectionalLight3D.new()
	stage.add_child(light)
	light.rotation_degrees = Vector3(-52, -32, 0)
	light.light_energy = 1.7
	light.shadow_enabled = true
	var env := WorldEnvironment.new()
	var settings := Environment.new()
	settings.background_mode = Environment.BG_COLOR
	settings.background_color = Color(0.13, 0.18, 0.21)
	settings.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	settings.ambient_light_color = Color(0.75, 0.82, 0.92)
	settings.ambient_light_energy = 0.8
	env.environment = settings
	stage.add_child(env)
	for i in range(15):
		await process_frame
	await RenderingServer.frame_post_draw
	var error := root.get_texture().get_image().save_png("res://Assets/Previews/Environment/Godot_preview.png")
	print("Preview: ", error_string(error))
	stage.queue_free()
	quit(0 if error == OK else 1)
