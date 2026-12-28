extends Camera3D
## Free orbit follows the head position while preserving the player's view angle.

@export var target: Node3D
@export var distance := 9.5

const ORBIT_SCALE := 1.166
const Terrain := preload("res://Scripts/Terrain.gd")

var _yaw := 0.0
var _pitch := 0.54
var _view_yaw := 0.0
var _view_pitch := 0.54
var _zoom := 9.5
var _focus := Vector3.ZERO
var _arm_length := 0.0
var _initialized := false
var _dragging := false
var _probe := SphereShape3D.new()

func _ready() -> void:
	near = 0.02
	_probe.radius = 0.09
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_zoom = distance
	if is_instance_valid(target):
		target.get_global_transform_interpolated()

func _process(delta: float) -> void:
	if get_tree().paused and _dragging:
		_end_drag()
	if not is_instance_valid(target):
		return
	var target_frame := target.get_global_transform_interpolated()
	var close_view := 1.0 - smoothstep(0.8, 3.5, distance)
	var point := (target_frame.origin + Vector3.UP * 0.20).lerp(target_frame * Vector3(0, 0.025, -0.46), close_view)
	var tuning: Dictionary = GameTuning.values
	_pitch = clampf(_pitch, deg_to_rad(tuning.pitch_min), deg_to_rad(tuning.pitch_max))
	var follow := 1.0 - exp(-float(tuning.follow_rate) * delta)
	var turn := 1.0 - exp(-float(tuning.orbit_rate) * delta)
	if not _initialized:
		_focus = point
		_view_yaw = _yaw
		_view_pitch = _pitch
		_zoom = distance
		_initialized = true
	else:
		_focus = _focus.lerp(point, follow)
		_view_yaw = lerp_angle(_view_yaw, _yaw, turn)
		_view_pitch = lerpf(_view_pitch, _pitch, turn)
		_zoom = lerpf(_zoom, distance, follow)
	_focus.y = maxf(_focus.y, Terrain.height_at(_focus.x, _focus.z) + 0.25)
	var direction := Vector3(sin(_view_yaw) * cos(_view_pitch), sin(_view_pitch), cos(_view_yaw) * cos(_view_pitch))
	var arm := _zoom * ORBIT_SCALE
	if close_view > 0.0:
		# Keep the camera outside the head's fitted ellipsoid at close range.
		var inverse := target_frame.affine_inverse()
		var radii := Vector3(0.416, 0.253, 0.463)
		var origin := ((inverse * _focus) - Vector3(0, 0.025, -0.46)) / radii
		var ray_dir := (inverse.basis * direction) / radii
		var a := ray_dir.dot(ray_dir)
		var b := origin.dot(ray_dir)
		var discriminant := b * b - a * (origin.dot(origin) - 1.0)
		if discriminant > 0.0 and a > 0.0:
			var exit_distance := (-b + sqrt(discriminant)) / a
			arm = maxf(arm, exit_distance + 0.07 * close_view)
	var desired := _focus + direction * arm
	desired.y += float(tuning.camera_height)
	desired.y = maxf(desired.y, Terrain.height_at(desired.x, desired.z) + 0.35)
	var offset := desired - _focus
	var full_length := offset.length()
	var allowed := full_length
	if full_length > 0.001:
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = _probe
		query.collision_mask = 25
		query.transform = Transform3D(Basis.IDENTITY, _focus)
		query.motion = offset
		var fractions := get_world_3d().direct_space_state.cast_motion(query)
		allowed = maxf(0.01, full_length * fractions[0] - 0.025)
	if _arm_length <= 0.0 or allowed < _arm_length:
		_arm_length = allowed
	else:
		_arm_length = minf(allowed, _arm_length + delta * 8.0)
	global_position = _focus + offset.normalized() * minf(_arm_length, full_length)
	look_at(_focus, Vector3.UP)

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and not event.pressed:
		if _dragging:
			_end_drag()
	elif _dragging and event is InputEventMouseMotion:
		var tuning: Dictionary = GameTuning.values
		_yaw = wrapf(_yaw - event.screen_relative.x * float(tuning.mouse_sensitivity), -PI, PI)
		_pitch = clampf(_pitch + event.screen_relative.y * float(tuning.mouse_sensitivity) * float(tuning.vertical_sensitivity), deg_to_rad(tuning.pitch_min), deg_to_rad(tuning.pitch_max))

func _unhandled_input(event: InputEvent) -> void:
	if get_tree().paused or not event is InputEventMouseButton or not event.pressed:
		return
	match event.button_index:
		MOUSE_BUTTON_RIGHT:
			_dragging = true
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		MOUSE_BUTTON_WHEEL_UP:
			GameTuning.set_value("distance", distance - _zoom_step())
			distance = GameTuning.values.distance
		MOUSE_BUTTON_WHEEL_DOWN:
			GameTuning.set_value("distance", distance + _zoom_step())
			distance = GameTuning.values.distance

func _zoom_step() -> float:
	return float(GameTuning.values.zoom_step) * clampf(distance / 4.0, 0.12, 1.0)

func _end_drag() -> void:
	_dragging = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and _dragging:
		_end_drag()
