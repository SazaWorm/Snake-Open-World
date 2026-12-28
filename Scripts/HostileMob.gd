extends Node3D
## Существо патрулирует местность и приближается к змейке.

const Terrain := preload("res://Scripts/Terrain.gd")
var target: Node3D
var decorations: Node3D
var _position := Vector2.ZERO
var _phase := 0.0
var _retreat := 0.0
var alert := false


func place_at(p: Vector2, phase: float) -> void:
	_position = p
	_phase = phase
	_update_visual()


func advance(delta: float) -> bool:
	if not is_instance_valid(target):
		return false
	_phase += delta * 2.0
	_retreat = maxf(0.0, _retreat - delta)
	var player := Vector2(target.global_position.x, target.global_position.z)
	var offset := player - _position
	var distance := offset.length()
	alert = GameTuning.values.mob_chase and distance < float(GameTuning.values.mob_detection) and _retreat <= 0.0
	var direction := Vector2(cos(_phase * 0.47), sin(_phase * 0.39)).normalized()
	var speed := float(GameTuning.values.mob_patrol)
	if _retreat > 0.0:
		direction = -offset.normalized()
		speed = 3.2
	elif alert and distance > 0.001:
		direction = offset / distance
		speed = float(GameTuning.values.mob_speed)
	var candidate := (_position + direction * speed * delta).clamp(Vector2(-77, -77), Vector2(77, 77))
	if not is_instance_valid(decorations) or decorations.call("is_clear", candidate, 0.6):
		_position = candidate
	if direction.length_squared() > 0.01:
		rotation.y = atan2(-direction.x, -direction.y)
	_update_visual()
	if alert and distance < 0.95:
		_retreat = 3.0
		alert = false
		return true
	return false


func _update_visual() -> void:
	global_position = Vector3(_position.x, Terrain.height_at(_position.x, _position.y), _position.y)
	$Visual.position.y = 0.47 + sin(_phase * 3.0) * 0.065
	$Visual.scale = Vector3(1.0, 1.0 + sin(_phase * 3.0) * 0.07, 1.0)
