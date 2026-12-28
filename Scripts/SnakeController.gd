extends Node3D
## W разгоняет, S тормозит, A и D поворачивают голову.

const Terrain := preload("res://Scripts/Terrain.gd")
@export var snake_color := Color(0.12, 0.69, 0.48)
@export var decorations: Node3D
var _yaw := 0.0
var _turn_rate := 0.0
var _speed := 0.0
var _phase := 0.0
var _animation_time := 0.0
var _slow_time := 0.0
var _position := Vector2.ZERO

@onready var head: Node3D = $Head


func _ready() -> void:
	set_snake_color(snake_color)
	_update_head()
	$Body.initialize(head.position)


func set_snake_color(color: Color) -> void:
	snake_color = color
	var material := StandardMaterial3D.new()
	material.albedo_color = snake_color
	material.roughness = 0.48
	$Head/Skin.material_override = material
	$Body.material_override = material


func _physics_process(delta: float) -> void:
	_slow_time = maxf(0.0, _slow_time - delta)
	var throttle := Input.get_action_strength("move_forward")
	var brake := Input.get_action_strength("brake")
	var boost := Input.is_action_pressed("boost")
	var desired_speed := throttle * (8.0 if boost else 4.5) * (1.0 - brake)
	if _slow_time > 0.0:
		desired_speed *= 0.45
	_speed = move_toward(_speed, desired_speed, delta * (9.0 if brake > 0.0 else 4.5))
	var steer := Input.get_action_strength("turn_left") - Input.get_action_strength("turn_right")
	var desired_turn := steer * 1.9 * minf(_speed / 2.0, 1.0)
	_turn_rate = move_toward(_turn_rate, desired_turn, delta * 5.0)
	_yaw = wrapf(_yaw + _turn_rate * delta, -PI, PI)
	_phase += delta * _speed * 2.2
	var forward := Vector2(-sin(_yaw), -cos(_yaw))
	var sideways := Vector2(cos(_yaw), -sin(_yaw))
	var wave := sin(_phase) * 0.17
	var candidate := (_position + (forward + sideways * wave).normalized() * _speed * delta).clamp(Vector2(-78, -78), Vector2(78, 78))
	if not is_instance_valid(decorations) or decorations.call("is_clear", candidate, 0.35):
		_position = candidate
	_update_head()
	$Body.record(head.position, delta)
	_animation_time += delta
	head.rotation.x = sin(_phase) * 0.035 * minf(_speed / 4.5, 1.0)
	head.rotation.z = cos(_phase) * 0.025 * minf(_speed / 4.5, 1.0)
	var tongue_out := smoothstep(0.45, 0.85, sin(_animation_time * 2.5))
	$Head/Tongue.scale.z = maxf(tongue_out, 0.001)
	var blink := 1.0 - 0.9 * pow(maxf(0.0, cos(_animation_time * 1.35)), 180.0)
	$Head/LeftEye.scale.y = 0.29 * blink
	$Head/RightEye.scale.y = 0.29 * blink
	$Head/LeftPupil.scale.y = 0.16 * blink
	$Head/RightPupil.scale.y = 0.16 * blink


func slow_down() -> void:
	_slow_time = 1.3


func _update_head() -> void:
	head.position = Vector3(_position.x, Terrain.height_at(_position.x, _position.y) + 0.48, _position.y)
	head.rotation.y = _yaw
