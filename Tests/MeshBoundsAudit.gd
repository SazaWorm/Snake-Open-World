extends SceneTree

func _initialize() -> void:
	for name in ["snake_head", "snake_body_runtime", "snake_tail_runtime"]:
		var instance = load("res://Assets/Models/Snake/" + name + ".glb").instantiate()
		for child in instance.find_children("*", "MeshInstance3D", true, false):
			print(name, "/", child.name, " bounds=", child.mesh.get_aabb(), " transform=", child.transform)
		instance.free()
	for category in ["Trees", "Rocks", "Props"]:
		var dir := DirAccess.open("res://Assets/Models/Environment/" + category)
		for file in dir.get_files():
			if not file.ends_with(".glb"):
				continue
			var instance = load("res://Assets/Models/Environment/" + category + "/" + file).instantiate()
			var mesh: Mesh = (instance.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
			print(category, "/", file, " ", mesh.get_aabb(), " triangles=", mesh.get_faces().size() / 3)
			instance.free()
	quit()
