extends Node3D
## Visual motion stays local to the controlled head pivot.

@onready var _tongue: Array[Node3D] = [
	$Model/Tongue_Stem, $Model/Tongue_Fork_1, get_node("Model/Tongue_Fork_-1")
]
var _time := 0.0
var _motion := 0.0
var _tongue_amount := 0.0
var _tongue_origins: Array[Vector3] = []


func _ready() -> void:
	for part in _tongue:
		_tongue_origins.append(part.position)
	advance_animation(0.0, 0.0, 0.0, 0.0)


func advance_animation(delta: float, speed: float, turn_rate: float, travel_phase: float) -> float:
	_time += delta
	_motion = move_toward(_motion, clampf(speed / 4.5, 0.0, 1.0), delta * 3.0)
	var breath := sin(_time * TAU / 3.4)
	rotation.x = sin(travel_phase) * 0.018 * _motion + breath * 0.003
	rotation.z = cos(travel_phase) * 0.012 * _motion - clampf(turn_rate / 1.9, -1.0, 1.0) * 0.012
	var cycle := fposmod(_time, 4.2)
	_tongue_amount = maxf(_flick(cycle, 0.8), maxf(_flick(cycle, 1.13), _flick(cycle, 1.46)))
	for i in range(_tongue.size()):
		var part := _tongue[i]
		part.position = _tongue_origins[i] + Vector3.BACK * (1.0 - _tongue_amount) * 0.46
		part.visible = _tongue_amount > 0.02
	return breath


func _flick(time: float, start: float) -> float:
	var t := time - start
	return smoothstep(0.0, 0.11, t) * (1.0 - smoothstep(0.17, 0.31, t))
