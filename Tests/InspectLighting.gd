extends SceneTree

func _initialize() -> void:
	for object in [ProceduralSkyMaterial.new(), Environment.new(), DirectionalLight3D.new()]:
		print("CLASS ", object.get_class())
		for property in object.get_property_list():
			var name: String = property.name
			if name.begins_with("fog_") or name.begins_with("shadow_") or name.begins_with("sky_") or name.begins_with("ground_") or name.begins_with("tonemap_") or name.begins_with("ambient_") or name.begins_with("reflected_") or name.begins_with("adjustment_") or name.begins_with("directional_") or name in ["light_energy", "light_color", "light_angular_distance", "shadow_enabled"]:
				print(name, "=", object.get(name))
		if object is Node:
			object.free()
	quit()
