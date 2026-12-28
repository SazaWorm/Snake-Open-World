extends "res://Scripts/Food.gd"
## Keeps the existing collection behaviour with the Blender pickup models.

const MODELS := [
	preload("res://Assets/Models/Environment/Pickups/coin_01.glb"),
	preload("res://Assets/Models/Environment/Pickups/banknotes_01.glb"),
	preload("res://Assets/Models/Environment/Pickups/coin_stack_01.glb")
]

func setup(item_kind: int, phase: float) -> void:
	kind = item_kind
	_phase = phase
	_visual.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_visual)
	var model := MODELS[kind].instantiate() as Node3D
	_visual.add_child(model)
	model.position.y = [-.04, -.11, -.16][kind]
	if kind == 0:
		model.rotation.x = .85
