extends "res://Scripts/FoodSpawner.gd"
## Uses the same spawn and collection rules with the new pickup scene.

const ENVIRONMENT_FOOD := preload("res://Scenes/EnvironmentFood.tscn")

func _spawn(near_start: bool, kind: int = -1) -> bool:
	for attempt in range(40):
		var p: Vector2
		if near_start:
			p = Vector2(_rng.randf_range(-8, 8), _rng.randf_range(-8, 8))
			if p.length() < 2.0:
				continue
		else:
			p = Vector2(_rng.randf_range(-72, 72), _rng.randf_range(-72, 72))
		if is_instance_valid(decorations) and not decorations.call("is_clear", p, 0.55):
			continue
		var clear := true
		for food in _foods:
			if Vector2(food.position.x, food.position.z).distance_squared_to(p) < 2.25:
				clear = false
				break
		if not clear:
			continue
		var food := ENVIRONMENT_FOOD.instantiate()
		food.setup(kind if kind >= 0 else _rng.randi_range(0, 2), _rng.randf_range(0, TAU))
		food.position = Vector3(p.x, Terrain.height_at(p.x, p.y) + 0.58, p.y)
		add_child(food)
		_foods.append(food)
		return true
	return false
