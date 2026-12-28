extends SceneTree

func _initialize() -> void:
	for category in ["Trees", "Rocks", "Vegetation", "Props"]:
		var dir := DirAccess.open("res://Assets/Models/Environment/" + category)
		for name in dir.get_files():
			if not name.ends_with(".glb"):
				continue
			var scene = load("res://Assets/Models/Environment/" + category + "/" + name).instantiate()
			var node: MeshInstance3D = scene.find_children("*", "MeshInstance3D", true, false)[0]
			var box := node.mesh.get_aabb()
			print(category, "/", name, " bottom=", snappedf(box.position.y, .001), " top=", snappedf(box.end.y, .001), " transform=", node.transform)
			scene.free()
	quit()
