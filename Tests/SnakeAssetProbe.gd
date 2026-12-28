extends SceneTree

func _initialize() -> void:
	for path in ["res://Assets/Models/Snake/snake_head.glb", "res://Assets/Models/Snake/snake_body_section.glb", "res://Assets/Models/Snake/snake_tail.glb"]:
		var root_node: Node = load(path).instantiate()
		print(path, "\n", root_node.get_tree_string_pretty())
		for node in root_node.find_children("*", "MeshInstance3D", true, false):
			var instance := node as MeshInstance3D
			print(instance.name, " transform ", instance.transform, " bounds ", instance.mesh.get_aabb(), " surfaces ", instance.mesh.get_surface_count())
			if str(instance.name) == "Snake_Body_Section" or str(instance.name) == "Snake_Tail":
				for s in range(instance.mesh.get_surface_count()):
					var arrays := instance.mesh.surface_get_arrays(s)
					var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
					var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
					for i in range(mini(verts.size(), 6)):
						print("  ", s, " ", verts[i], " uv ", uvs[i])
		root_node.free()
	quit()
