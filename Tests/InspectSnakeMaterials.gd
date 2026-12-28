extends SceneTree

func _initialize() -> void:
	for path in ["res://Assets/Models/Snake/snake_body_runtime.glb", "res://Assets/Models/Snake/snake_tail_runtime.glb"]:
		var scene = load(path).instantiate()
		var mesh: Mesh = scene.find_children("*", "MeshInstance3D", true, false)[0].mesh
		print(path, " surfaces=", mesh.get_surface_count())
		for s in range(mesh.get_surface_count()):
			var arrays := mesh.surface_get_arrays(s)
			var mat := mesh.surface_get_material(s) as StandardMaterial3D
			print("surface=", s, " vertices=", arrays[Mesh.ARRAY_VERTEX].size(), " indices=", arrays[Mesh.ARRAY_INDEX].size(), " aabb=", mesh.get_aabb(), " material=", mat.resource_name, " albedo=", mat.albedo_color, " roughness=", mat.roughness, " metallic=", mat.metallic, " normal_enabled=", mat.normal_enabled, " normal_scale=", mat.normal_scale, " rough_channel=", mat.roughness_texture_channel, " rough_tex=", mat.roughness_texture != null, " albedo_tex=", mat.albedo_texture != null)
		scene.free()
	quit()
