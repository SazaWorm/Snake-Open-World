extends Node3D
## Autonomous prototype. The arena advances all snakes once per physics tick.

const Terrain := preload("res://Scripts/Terrain.gd")
const Contact := preload("res://Scripts/SnakeContactGeometry.gd")
const Skins := preload("res://Scripts/SnakeSkins.gd")
const GpuBody := preload("res://Scripts/SnakeGpuBody.gd")
const HeadAnimation := preload("res://Scripts/SnakeHybridAnimation.gd")
const SEGMENTS := 14
const SPACING := 0.60
const TRAIL_STEP := 0.12
const HEAD_HALF := Vector3(0.32, 0.20, 0.40)
const BODY_HALF := Vector3(0.23, 0.17, 0.285)
const FIRST := 0.72
const SPEED := 3.5
const TURN_SPEED := 1.65

var snake_id := 0
var skin_id := Skins.DEFAULT_ID
var alive := true
var yaw := 0.0
var position_xz := Vector2.ZERO
var speed := SPEED
var _turn := 0.0
var _desired_turn := 0.0
var _think := 0.0
var _rng := RandomNumberGenerator.new()
var _trail: Array[Vector3] = []
var _head_node: Node3D
var _visual
var _render_body
var _phase := 0.0
var _snapshot: Dictionary
var _decor

func setup(id: int, pos: Vector2, angle: float, decor, selected_skin := Skins.DEFAULT_ID) -> void:
	snake_id = id
	skin_id = Skins.valid_id(selected_skin)
	position_xz = pos
	yaw = angle
	_decor = decor
	_rng.seed = 8191 + id * 313
	_think = _rng.randf_range(0.1, 1.2)
	_make_visuals()
	var back := Vector3(sin(yaw), 0, cos(yaw))
	var center := _center(pos)
	for i in range(ceili((FIRST + SEGMENTS * SPACING + 1.0) / TRAIL_STEP) + 1):
		var p := center + back * i * TRAIL_STEP
		p.y = Terrain.height_at(p.x, p.z) + 0.25
		_trail.append(p)
	_update_parts()

func _make_visuals() -> void:
	var skin := Skins.resources(skin_id)
	if skin.is_empty():
		push_error("Не удалось создать визуальную модель NPC")
		return
	_head_node = Node3D.new()
	_head_node.name = "Head"
	_visual = HeadAnimation.new()
	_visual.name = "Visual"
	_visual.position.z = 0.37
	_visual.scale = Vector3.ONE * 0.8
	var model: Node3D = skin.head.instantiate()
	model.name = "Model"
	_visual.add_child(model)
	Skins.shade_head(model, skin.body_materials, skin_id)
	_head_node.add_child(_visual)
	add_child(_head_node)
	_render_body = GpuBody.new()
	_render_body.name = "Body"
	_render_body.length = FIRST + (SEGMENTS - 1) * SPACING + BODY_HALF.z - 0.37
	_render_body.target_length = _render_body.length
	add_child(_render_body)
	_render_body.set_skin_geometry(skin)
	_render_body.set_skin_materials(skin.body_materials)
	_render_body.set_cross_section_scale(Vector2.ONE * 0.8)

func _center(p: Vector2) -> Vector3:
	return Vector3(p.x, Terrain.height_at(p.x, p.y) + 0.25, p.y)

func _clear(p: Vector2, angle: float) -> bool:
	if Terrain._rim(p.x, p.y) > Terrain.PLAY_LIMIT - 2.0:
		return false
	return _decor == null or _decor.head_overlaps(p, 0.0, angle).is_empty()

func advance(delta: float) -> void:
	if not alive:
		return
	_think -= delta
	var forward := Vector2(-sin(yaw), -cos(yaw))
	if _think <= 0.0:
		_think = _rng.randf_range(0.65, 1.65)
		_desired_turn = _rng.randf_range(-0.85, 0.85)
		# Bias toward the center before reaching the boundary.
		if Terrain._rim(position_xz.x, position_xz.y) > 54.0:
			var inward := (-position_xz).normalized()
			var right := Vector2(-cos(yaw), sin(yaw))
			_desired_turn = clampf(inward.dot(right) * 2.0, -TURN_SPEED, TURN_SPEED)
	for distance in [0.7, 1.5, 2.5]:
		if not _clear(position_xz + forward * distance, yaw):
			var sign_turn := 1.0 if _desired_turn >= 0.0 else -1.0
			var best := -1.0
			for direction in [sign_turn, -sign_turn]:
				var candidate_yaw: float = yaw + float(direction) * 0.8
				var candidate_forward := Vector2(-sin(candidate_yaw), -cos(candidate_yaw))
				var score := 0.0
				for d in [0.7, 1.5, 2.5]:
					if _clear(position_xz + candidate_forward * d, candidate_yaw):
						score += 1.0
				if score > best:
					best = score
					_desired_turn = direction * TURN_SPEED
			break
	_turn = move_toward(_turn, _desired_turn, 4.0 * delta)
	yaw = wrapf(yaw + _turn * delta, -PI, PI)
	forward = Vector2(-sin(yaw), -cos(yaw))
	var next := position_xz + forward * speed * delta
	if _clear(next, yaw):
		position_xz = next
	_record(_center(position_xz))
	_phase += delta * speed * 2.2
	if _visual != null:
		_render_body.set_breath(_visual.advance_animation(delta, speed, _turn, _phase))
	_update_parts()

func _record(center: Vector3) -> void:
	var last := _trail[0]
	var gap := last.distance_to(center)
	while gap >= TRAIL_STEP:
		last = last.lerp(center, TRAIL_STEP / gap)
		_trail.push_front(last)
		gap = last.distance_to(center)
	var limit := ceili((FIRST + SEGMENTS * SPACING + 1.0) / TRAIL_STEP) + 1
	while _trail.size() > limit:
		_trail.pop_back()

func _update_parts() -> void:
	var center := _center(position_xz)
	var head_pose := Transform3D(Basis(Vector3.UP, yaw), center)
	if _head_node != null:
		_head_node.global_transform = head_pose
	if _render_body != null:
		_render_body._head = _render_body.to_local(_visual.global_position)
		_render_body._trail.clear()
		var distance := 0.0
		var last := center
		for point in _trail:
			distance += last.distance_to(point)
			last = point
			if distance >= 0.37:
				_render_body._trail.append(_render_body.to_local(point))
		_render_body._rebuild()
	var boxes: Array = []
	var previous := center
	var along := 0.0
	var part_index := 0
	for point in _trail:
		var span: float = previous.distance_to(point)
		while part_index < SEGMENTS and along + span >= FIRST + part_index * SPACING:
			var target := FIRST + part_index * SPACING
			var p: Vector3 = previous.lerp(point, clampf((target - along) / maxf(span, 0.00001), 0, 1))
			var back: Vector3 = (point - previous).normalized()
			var right := Vector3.UP.cross(back).normalized()
			var basis := Basis(right, back.cross(right).normalized(), back)
			var pose := Transform3D(basis, p)
			boxes.append(Contact.box(pose, BODY_HALF))
			part_index += 1
		along += span
		previous = point
	_snapshot = {"id": snake_id, "head": Contact.box(head_pose, HEAD_HALF), "body": boxes}

func snapshot() -> Dictionary:
	return _snapshot

func die() -> void:
	if not alive:
		return
	alive = false
	set_physics_process(false)
	hide()
