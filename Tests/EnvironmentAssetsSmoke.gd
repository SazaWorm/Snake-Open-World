extends SceneTree
## Loads each standalone environment GLB and checks its imported mesh.

const ROOT := "res://Assets/Models/Environment"
var failures := 0
var count := 0

func _initialize() -> void:
	var folders := [ROOT.path_join("Trees"), ROOT.path_join("Rocks"), ROOT.path_join("Vegetation"),
		ROOT.path_join("Props"), ROOT.path_join("Pickups"), "res://Assets/Models/EnvironmentLOD/Trees"]
	for folder in folders:
		for file in DirAccess.get_files_at(folder):
			if file.get_extension() != "glb":
				continue
			count += 1
			var packed := load(folder.path_join(file)) as PackedScene
			if packed == null:
				_fail(file, "scene")
				continue
			var instance := packed.instantiate()
			var meshes := instance.find_children("*", "MeshInstance3D", true, false)
			if meshes.is_empty():
				_fail(file, "mesh")
			for node in meshes:
				var mesh := (node as MeshInstance3D).mesh
				for surface in range(mesh.get_surface_count()):
					var arrays := mesh.surface_get_arrays(surface)
					if arrays[Mesh.ARRAY_VERTEX] == null or arrays[Mesh.ARRAY_TEX_UV] == null or arrays[Mesh.ARRAY_COLOR] == null:
						_fail(file, "vertex attributes")
					var mat := mesh.surface_get_material(surface) as StandardMaterial3D
					if mat == null or not mat.vertex_color_use_as_albedo or not mat.normal_enabled:
						_fail(file, "material")
			instance.free()
	var wrappers := 0
	for file in DirAccess.get_files_at("res://Assets/Scenes/Environment"):
		if file.get_extension() != "tscn":
			continue
		var packed := load("res://Assets/Scenes/Environment/" + file) as PackedScene
		if packed == null:
			_fail(file, "collision scene")
			continue
		var instance := packed.instantiate()
		if not instance is StaticBody3D or instance.find_children("*", "CollisionShape3D", true, false).is_empty():
			_fail(file, "collision shape")
		instance.free()
		wrappers += 1
	print("Environment assets: ", count, ", collision scenes: ", wrappers, ", failures: ", failures)
	quit(1 if failures > 0 or count != 42 or wrappers != 17 else 0)


func _fail(file: String, reason: String) -> void:
	failures += 1
	push_error(file + ": " + reason)
