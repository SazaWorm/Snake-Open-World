extends SceneTree

func _initialize() -> void:
	for path in [
		"res://Assets/Models/Environment/Trees/oak_01.glb",
		"res://Assets/Models/Environment/Rocks/boulder_01.glb",
		"res://Assets/Models/Environment/Vegetation/fern_01.glb",
		"res://Assets/Models/Environment/Props/barrel_01.glb",
		"res://Assets/Models/Environment/Pickups/coin_01.glb"
	]:
		var scene = load(path).instantiate()
		var mesh: Mesh = scene.find_children("*", "MeshInstance3D", true, false)[0].mesh
		for s in range(mesh.get_surface_count()):
			var mat := mesh.surface_get_material(s) as StandardMaterial3D
			print(path, " surface=", s, " roughness=", mat.roughness, " metallic=", mat.metallic, " normal=", mat.normal_enabled, " normal_scale=", mat.normal_scale, " vertex_color=", mat.vertex_color_use_as_albedo, " albedo_texture=", mat.albedo_texture != null)
		scene.free()
	quit()
