extends Node3D
## Монеты и пачки купюр используют общие объёмные фигуры.

var kind := 0
var _visual := Node3D.new()
var _phase := 0.0
var _age := 0.0
static var _models := {}
static var _materials := {}


func setup(item_kind: int, phase: float) -> void:
	kind = item_kind
	_phase = phase
	if _models.is_empty():
		_create_resources()
	add_child(_visual)
	match kind:
		0:
			var coin := Node3D.new()
			_visual.add_child(coin)
			coin.rotation.x = 0.95
			_coin(coin)
		1:
			_banknotes(_visual)
		2:
			for i in range(3):
				var coin := Node3D.new()
				_visual.add_child(coin)
				coin.position = Vector3((i - 1) * 0.045, (i - 1) * 0.105, 0)
				coin.rotation.y = i * 0.35
				_coin(coin)


func _process(delta: float) -> void:
	_age += delta
	_visual.position.y = sin(_age * 2.5 + _phase) * 0.09
	_visual.rotation.y = _age * 0.55 + _phase
	_visual.rotation.z = sin(_age * 2.0 + _phase) * 0.07


func _coin(parent: Node3D) -> void:
	_part(parent, "disc", "gold", Vector3.ZERO, Vector3(0.59, 0.085, 0.59))
	for y in [-0.046, 0.046]:
		_part(parent, "ring", "rim", Vector3(0, y, 0), Vector3(0.55, 0.22, 0.55))
		var emblem := _part(parent, "box", "rim", Vector3(0, y, 0), Vector3(0.18, 0.025, 0.18))
		emblem.rotation.y = PI / 4.0
		_part(parent, "disc", "gold", Vector3(0, y * 1.3, 0), Vector3(0.09, 0.022, 0.09))


func _banknotes(parent: Node3D) -> void:
	parent.rotation.z = 0.12
	for i in range(7):
		var paper := "paper" if i % 2 == 0 else "edge"
		_part(parent, "box", paper, Vector3(0, (i - 3) * 0.038, 0), Vector3(0.70, 0.035, 0.44))
	var top := 0.135
	for x in [-0.30, 0.30]:
		_part(parent, "box", "print", Vector3(x, top, 0), Vector3(0.015, 0.009, 0.35))
	for z in [-0.17, 0.17]:
		_part(parent, "box", "print", Vector3(0, top, z), Vector3(0.60, 0.009, 0.014))
	_part(parent, "disc", "print", Vector3(-0.17, top, 0), Vector3(0.15, 0.012, 0.21))
	_part(parent, "disc", "print", Vector3(0.17, top, 0), Vector3(0.15, 0.012, 0.21))
	_part(parent, "box", "strap", Vector3(0, top + 0.01, 0), Vector3(0.13, 0.018, 0.45))
	for z in [-0.225, 0.225]:
		_part(parent, "box", "strap", Vector3(0, 0, z), Vector3(0.13, 0.27, 0.015))


func _part(parent: Node3D, model: String, material: String, pos: Vector3, size: Vector3) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = _models[model]
	part.material_override = _materials[material]
	part.position = pos
	part.scale = size
	parent.add_child(part)
	return part


static func _create_resources() -> void:
	var disc := CylinderMesh.new()
	disc.top_radius = 0.5
	disc.bottom_radius = 0.5
	disc.height = 1.0
	disc.radial_segments = 32
	var ring := TorusMesh.new()
	ring.inner_radius = 0.39
	ring.outer_radius = 0.5
	ring.rings = 32
	ring.ring_segments = 8
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	_models = {"disc": disc, "ring": ring, "box": box}
	for entry in [
		["gold", Color(0.92, 0.56, 0.075), 0.75],
		["rim", Color(1.0, 0.78, 0.24), 0.65],
		["paper", Color(0.51, 0.78, 0.49), 0.0],
		["edge", Color(0.35, 0.59, 0.34), 0.0],
		["print", Color(0.13, 0.39, 0.24), 0.0],
		["strap", Color(0.96, 0.84, 0.58), 0.0]]:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = entry[1]
		mat.metallic = entry[2]
		mat.roughness = 0.28 if entry[2] > 0.0 else 0.8
		_materials[entry[0]] = mat
