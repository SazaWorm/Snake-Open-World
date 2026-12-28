extends Node3D
## Повторяющиеся модели рисуются группами через MultiMesh.

const Terrain := preload("res://Scripts/Terrain.gd")
const CELL_SIZE := 6.0
const MAX_OBSTACLE_RADIUS := 2.1
var _cells := {}
var _groups := {}
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 82471
	_define_models()
	for i in range(230):
		var p := _random_point()
		var scale_factor := _rng.randf_range(0.75, 1.45)
		var radius := 1.35 * scale_factor
		if not is_clear(p, radius):
			continue
		_add_obstacle(p, radius)
		var base := Vector3(p.x, Terrain.height_at(p.x, p.y), p.y)
		_add("trunk", base + Vector3.UP * 1.05 * scale_factor, Vector3(0.37, 1.15, 0.37) * scale_factor)
		var crown := "leaf_light" if _rng.randf() > 0.5 else "leaf_dark"
		_add(crown, base + Vector3.UP * 2.65 * scale_factor, Vector3(1.35, 1.5, 1.35) * scale_factor)
		_add(crown, base + Vector3(0.55, 3.4, 0.15) * scale_factor, Vector3(0.9, 1.0, 0.9) * scale_factor)
	for i in range(160):
		var p := _random_point()
		var s := _rng.randf_range(0.45, 1.25)
		if not is_clear(p, s):
			continue
		_add_obstacle(p, s)
		var base := Vector3(p.x, Terrain.height_at(p.x, p.y), p.y)
		_add("rock", base + Vector3.UP * s * 0.3, Vector3(s, s * 0.75, s * 0.85))
	for i in range(300):
		var p := _random_point()
		if not is_clear(p, 0.45):
			continue
		var base := Vector3(p.x, Terrain.height_at(p.x, p.y), p.y)
		var s := _rng.randf_range(0.3, 0.65)
		_add("bush", base + Vector3.UP * s * 0.55, Vector3(s, s * 0.8, s))
	for i in range(1100):
		var p := _random_point()
		if not is_clear(p, 0.12):
			continue
		var base := Vector3(p.x, Terrain.height_at(p.x, p.y), p.y)
		if _rng.randf() < 0.45:
			var petal := "pink" if _rng.randf() > 0.5 else "cream"
			for j in range(4):
				var angle := TAU * j / 4.0
				_add(petal, base + Vector3(cos(angle) * 0.095, 0.23, sin(angle) * 0.095), Vector3(0.095, 0.08, 0.095))
			_add("gold", base + Vector3.UP * 0.26, Vector3(0.075, 0.075, 0.075))
		else:
			for j in range(3):
				var offset := Vector3(cos(TAU * j / 3.0), 0, sin(TAU * j / 3.0)) * 0.09
				_add("grass", base + offset + Vector3.UP * 0.14, Vector3(0.07, _rng.randf_range(0.18, 0.32), 0.07))
	for i in range(18):
		var cloud := Vector3(_rng.randf_range(-75, 75), _rng.randf_range(13, 20), _rng.randf_range(-75, 75))
		for j in range(3):
			_add("cloud", cloud + Vector3(j * 2.0, sin(j * 1.5) * 0.5, 0), Vector3(2.8, 1.0, 1.7))
	for key in _groups:
		var group: Dictionary = _groups[key]
		var transforms: Array = group.transforms
		if transforms.is_empty():
			continue
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = group.mesh
		multi.instance_count = transforms.size()
		for i in range(transforms.size()):
			multi.set_instance_transform(i, transforms[i])
		var instance := MultiMeshInstance3D.new()
		instance.multimesh = multi
		if key == "cloud":
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(instance)


func is_clear(p: Vector2, radius: float) -> bool:
	var cell := _cell_at(p)
	var reach := ceili((radius + MAX_OBSTACLE_RADIUS) / CELL_SIZE)
	for y in range(cell.y - reach, cell.y + reach + 1):
		for x in range(cell.x - reach, cell.x + reach + 1):
			for obstacle: Vector3 in _cells.get(Vector2i(x, y), []):
				if p.distance_squared_to(Vector2(obstacle.x, obstacle.y)) < (obstacle.z + radius) * (obstacle.z + radius):
					return false
	return true


func _cell_at(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / CELL_SIZE), floori(p.y / CELL_SIZE))


func _add_obstacle(p: Vector2, radius: float) -> void:
	var obstacle := Vector3(p.x, p.y, radius)
	var cell := _cell_at(p)
	if not _cells.has(cell):
		_cells[cell] = []
	_cells[cell].append(obstacle)


func _random_point() -> Vector2:
	var p := Vector2(_rng.randf_range(-75, 75), _rng.randf_range(-75, 75))
	while p.length() < 9.0:
		p = Vector2(_rng.randf_range(-75, 75), _rng.randf_range(-75, 75))
	return p


func _add(key: String, position: Vector3, size: Vector3) -> void:
	var rotation := Basis(Vector3.UP, _rng.randf_range(0, TAU))
	_groups[key].transforms.append(Transform3D(rotation.scaled_local(size), position))


func _define_models() -> void:
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.7
	trunk.bottom_radius = 1.0
	trunk.height = 2.0
	trunk.radial_segments = 8
	_register("trunk", trunk, Color(0.43, 0.24, 0.12))
	for item in [
		["leaf_light", Color(0.32, 0.66, 0.20), 10],
		["leaf_dark", Color(0.16, 0.51, 0.26), 10],
		["rock", Color(0.48, 0.53, 0.57), 7],
		["bush", Color(0.23, 0.58, 0.23), 9],
		["pink", Color(0.98, 0.35, 0.57), 8],
		["cream", Color(1.0, 0.92, 0.63), 8],
		["gold", Color(1.0, 0.68, 0.12), 8],
		["cloud", Color(0.91, 0.96, 1.0), 10]]:
		var sphere := SphereMesh.new()
		sphere.radius = 1.0
		sphere.height = 2.0
		sphere.radial_segments = item[2]
		sphere.rings = 4 if item[2] >= 9 else 3
		_register(item[0], sphere, item[1])
	var blade := PrismMesh.new()
	blade.size = Vector3(1, 2, 1)
	blade.left_to_right = 0.35
	_register("grass", blade, Color(0.37, 0.65, 0.23))


func _register(key: String, model: PrimitiveMesh, color: Color) -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.9
	model.material = material
	_groups[key] = {"mesh": model, "transforms": []}
