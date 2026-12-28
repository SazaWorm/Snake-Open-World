extends Node3D
## Keeps the original controls while using the Blender head and deformable body.

const Terrain := preload("res://Scripts/Terrain.gd")
const BodyShape := preload("res://Scripts/SnakeHybridBody.gd")
const HeadBlend := preload("res://Shaders/SnakeHeadBlend.gdshader")
const CollisionRig := preload("res://Scripts/SnakeCollisionRig.gd")
const StunStars := preload("res://Scripts/StunStars.gd")
const GroundEffects := preload("res://Scripts/SnakeGroundEffects.gd")
@export var snake_color := Color(0.12, 0.69, 0.48)
@export var decorations: Node3D
var _yaw := 0.0
var _turn_rate := 0.0
var _speed := 0.0
var _phase := 0.0
var _slow_time := 0.0
var _position := Vector2.ZERO
var _head_materials: Array[ShaderMaterial] = []
@export_range(0.2, 3.0) var stun_duration := 1.15
@export_range(0.0, 1.0) var control_restriction := 1.0
var _stun_left := 0.0
var _lift := 0.0
var _rig
var _stars
var _hiss_cooldown := 0.0
var _breath_timer := 5.0
var _ground_effects
@onready var head: Node3D = $Head


func _ready() -> void:
	var skin := $Head/Visual/Model/Snake_Head as MeshInstance3D
	for s in range(skin.mesh.get_surface_count()):
		var original := skin.mesh.surface_get_material(s) as StandardMaterial3D
		var body := $Body._materials[mini(s, $Body._materials.size() - 1)] as StandardMaterial3D
		var mat := ShaderMaterial.new()
		mat.shader = HeadBlend
		mat.set_shader_parameter("head_color", original.albedo_texture)
		mat.set_shader_parameter("head_normal", original.normal_texture)
		mat.set_shader_parameter("head_rough", original.roughness_texture)
		mat.set_shader_parameter("head_depth", original.normal_scale)
		mat.set_shader_parameter("body_color", body.albedo_texture)
		mat.set_shader_parameter("body_normal", body.normal_texture)
		mat.set_shader_parameter("body_rough", body.roughness_texture)
		mat.set_shader_parameter("body_depth", body.normal_scale)
		skin.set_surface_override_material(s, mat)
		_head_materials.append(mat)
	set_snake_color(snake_color)
	_update_head()
	head.reset_physics_interpolation()
	$Body.initialize(head.position)
	_ground_effects = GroundEffects.new()
	add_child(_ground_effects)
	_rig = CollisionRig.new()
	add_child(_rig)
	_stars = StunStars.new()
	head.add_child(_stars)
	if is_instance_valid(decorations) and decorations.has_signal("rammed"):
		decorations.rammed.connect(_on_rammed)
		decorations.bumped.connect(_on_bumped)


func set_snake_color(color: Color) -> void:
	snake_color = color
	for mat in _head_materials:
		mat.set_shader_parameter("tint", Color.WHITE.lerp(color, 0.16))
	$Body.set_tint(color)


func _physics_process(delta: float) -> void:
	var tuning: Dictionary = GameTuning.values
	_stun_left = maxf(0.0, _stun_left - delta)
	var control := 1.0 - control_restriction * smoothstep(0.0, 0.4, _stun_left)
	_stars.update_stars(delta, _stun_left, stun_duration)
	_slow_time = maxf(0.0, _slow_time - delta)
	var throttle := Input.get_action_strength("move_forward")
	var brake := Input.get_action_strength("brake")
	var boost := Input.is_action_pressed("boost")
	var target_speed := float(tuning.max_speed if boost else tuning.speed)
	var desired_speed := throttle * maxf(float(tuning.min_speed), target_speed) * (1.0 - brake) * control
	if _slow_time > 0.0:
		desired_speed *= 0.45
	var rate := float(tuning.braking) if brake > 0.0 else (float(tuning.acceleration) if desired_speed > _speed else float(tuning.deceleration))
	_speed = move_toward(_speed, desired_speed, delta * rate)
	var steer := Input.get_action_strength("turn_left") - Input.get_action_strength("turn_right")
	var desired_turn := steer * float(tuning.turn_speed) * clampf(_speed / 2.0, 0.25, 1.0) * control
	_turn_rate = move_toward(_turn_rate, desired_turn, delta * float(tuning.turn_smoothing))
	var next_yaw := wrapf(_yaw + _turn_rate * delta, -PI, PI)
	if is_instance_valid(decorations) and decorations.has_method("head_overlaps") and absf(angle_difference(_yaw, next_yaw)) > 0.0001:
		if decorations.head_overlaps(_position, _lift, next_yaw).is_empty():
			_yaw = next_yaw
	else:
		_yaw = next_yaw
	_phase += delta * _speed * 2.2
	var forward := Vector2(-sin(_yaw), -cos(_yaw))
	var sideways := Vector2(cos(_yaw), -sin(_yaw))
	var wave := sin(_phase) * float(tuning.wave)
	var displacement := (forward + sideways * wave).normalized() * _speed * delta
	# Small swept steps prevent crossing thin obstacles between physics ticks.
	var steps := maxi(1, ceili(displacement.length() / 0.12))
	for step in range(steps):
		var candidate := (_position + displacement / steps).clamp(Vector2.ONE * -Terrain.PLAY_LIMIT, Vector2.ONE * Terrain.PLAY_LIMIT)
		var rim := Terrain._rim(candidate.x, candidate.y)
		if rim > Terrain.PLAY_LIMIT:
			candidate *= Terrain.PLAY_LIMIT / rim
		var wanted := _self_height(candidate)
		if is_instance_valid(decorations) and decorations.has_method("desired_crossing_height"):
			wanted = maxf(wanted, decorations.desired_crossing_height(candidate, _yaw))
		_lift = move_toward(_lift, wanted, 3.5 * delta / steps)
		var clear := true
		if is_instance_valid(decorations):
			if decorations.has_method("movement_clear"):
				clear = decorations.movement_clear(candidate, _lift, 0.35, _speed, _yaw)
			else:
				clear = decorations.is_clear(candidate, 0.35)
		if clear and _lift + 0.06 >= _self_required(candidate):
			_position = candidate
		else:
			break
	_update_head()
	_ground_effects.update_contact(head, _speed, _turn_rate, boost)
	$Body.set_breath($Head/Visual.advance_animation(delta, _speed, _turn_rate, _phase))
	if _stun_left > 0.0:
		$Head/Visual.rotation.x += (0.12 * sin(_stun_left * 18.0) - 0.09) * minf(_stun_left * 4.0, 1.0)
	_hiss_cooldown = maxf(0.0, _hiss_cooldown - delta)
	var sound := get_node_or_null("../Sound")
	if $Head/Visual._tongue_amount > 0.7 and _hiss_cooldown <= 0.0 and sound != null:
		sound.play_effect("hiss")
		_hiss_cooldown = 1.0
	_breath_timer -= delta
	if _breath_timer <= 0.0:
		if sound != null:
			sound.play_effect("breath")
		_breath_timer = randf_range(6.0, 13.0)
	$Body.record(head.position, delta)
	if _rig != null:
		_rig.update_trail(head, $Body.collision_frames, $Body.length, $Body.collision_revision)


func slow_down() -> void:
	_slow_time = 1.3

func _on_rammed(_material: String, sound: String) -> void:
	_stun_left = maxf(_stun_left, stun_duration)
	_speed *= 0.35
	var audio := get_node_or_null("../Sound")
	if audio != null:
		audio.play_effect(sound)
		audio.play_effect("dizzy")

func _on_bumped(sound: String) -> void:
	var audio := get_node_or_null("../Sound")
	if audio != null:
		audio.play_effect(sound)

func _self_required(p: Vector2) -> float:
	return _self_lift(p, true)

func _self_height(p: Vector2) -> float:
	return _self_lift(p, false)

func _self_lift(p: Vector2, hard: bool) -> float:
	var result := 0.0
	var trail: Array = $Body._trail
	var previous: Vector3 = $Body._head
	var along := 0.0
	var base := Terrain.height_at(p.x, p.y) + BodyShape.CENTER_HEIGHT
	for i in range(trail.size()):
		var point: Vector3 = trail[i]
		along += previous.distance_to(point)
		previous = point
		# The trail also contains unused history for future growth.
		if along > $Body.length:
			break
		if along < 2.2 or i % 3 != 1:
			continue
		var distance := p.distance_to(Vector2(point.x, point.z))
		if distance < (0.62 if hard else 1.2):
			var height := maxf(0.0, point.y + 0.54 - base)
			var weight := 1.0 if hard else 1.0 - smoothstep(0.62, 1.2, distance)
			result = maxf(result, height * weight)
	return result


func _update_head() -> void:
	head.position = Vector3(_position.x, Terrain.height_at(_position.x, _position.y) + BodyShape.CENTER_HEIGHT + _lift, _position.y)
	head.rotation.y = _yaw
