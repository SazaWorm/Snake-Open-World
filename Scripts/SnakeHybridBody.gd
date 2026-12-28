extends MeshInstance3D
## Deforms the imported Blender body and tail along the head's trail.

const BODY := preload("res://Assets/Models/Snake/snake_body_runtime.glb")
const TAIL := preload("res://Assets/Models/Snake/snake_tail_runtime.glb")
const Terrain := preload("res://Scripts/Terrain.gd")
const CENTER_HEIGHT := 0.28
const STEP := 0.14
const MODULE_LENGTH := 1.2
const TAIL_LENGTH := 1.6
const FRAME_STEP := 0.07
const IDLE_INTERVAL := 1.0 / 20.0
var length := 5.4
var target_length := 5.4
var _trail: Array[Vector3] = []
var _head := Vector3.ZERO
var _body_mesh: Mesh
var _tail_mesh: Mesh
var _materials: Array[Material] = []
var _breath := 0.0
var _idle_elapsed := 0.0


func _ready() -> void:
	_body_mesh = _load_mesh(BODY)
	_tail_mesh = _load_mesh(TAIL)
	for s in range(_body_mesh.get_surface_count()):
		var mat := _body_mesh.surface_get_material(s).duplicate() as StandardMaterial3D
		_materials.append(mat)


func _load_mesh(scene: PackedScene) -> Mesh:
	var instance := scene.instantiate()
	var result: Mesh = (instance.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	instance.free()
	return result


func set_tint(color: Color) -> void:
	for mat in _materials:
		(mat as StandardMaterial3D).albedo_color = Color.WHITE.lerp(color, 0.16)


func set_breath(value: float) -> void:
	_breath = clampf(value, -1.0, 1.0)


func initialize(head_position: Vector3) -> void:
	length = maxf(length, float(GameTuning.values.min_length))
	target_length = maxf(target_length, length)
	_head = head_position
	_trail.clear()
	for i in range(ceili((length + 12.0) / STEP) + 1):
		var z := head_position.z + i * STEP
		_trail.append(Vector3(head_position.x, Terrain.height_at(head_position.x, z) + CENTER_HEIGHT, z))
	_rebuild()


func record(head_position: Vector3, delta: float) -> void:
	var old_length := length
	var unchanged := _head.is_equal_approx(head_position)
	_head = head_position
	var minimum: float = GameTuning.values.min_length
	var maximum: float = GameTuning.values.max_length
	target_length = maxf(target_length, minimum)
	if maximum > 0.0:
		target_length = minf(target_length, maximum)
	length = move_toward(length, target_length, delta * float(GameTuning.values.growth_rate))
	var last := _trail[0]
	var gap := last.distance_to(_head)
	_idle_elapsed += delta
	if unchanged and is_equal_approx(old_length, length) and _idle_elapsed < IDLE_INTERVAL:
		return
	_idle_elapsed = 0.0
	while gap >= STEP:
		last = last.lerp(_head, STEP / gap)
		_trail.push_front(last)
		gap = last.distance_to(_head)
	var limit := ceili((target_length + 12.0) / STEP) + 2
	while _trail.size() > limit:
		_trail.pop_back()
	_rebuild()


func grow(amount: float) -> void:
	target_length += maxf(amount, 0.0)
	if GameTuning.values.max_length > 0.0:
		target_length = minf(target_length, float(GameTuning.values.max_length))
	# Extend the resting trail when growth exceeds the recorded reserve.
	if _trail.size() < 2:
		return
	var direction := (_trail[-1] - _trail[-2]).normalized()
	var required := ceili((target_length + 12.0) / STEP) + 2
	while _trail.size() < required:
		var next := _trail[-1] + direction * STEP
		next.y = Terrain.height_at(next.x, next.z) + CENTER_HEIGHT
		_trail.append(next)


func shrink(amount: float) -> void:
	target_length = maxf(float(GameTuning.values.min_length), target_length - maxf(amount, 0.0))


func _frames() -> Array[Transform3D]:
	var points: Array[Vector3] = [_head]
	var distances: Array[float] = [0.0]
	for p in _trail:
		var d: float = points.back().distance_to(p)
		if d > 0.0001:
			points.append(p)
			distances.append(distances.back() + d)
		if distances.back() >= length + FRAME_STEP:
			break
	var frames: Array[Transform3D] = []
	var segment := 0
	for i in range(ceili(length / FRAME_STEP) + 1):
		var d := minf(i * FRAME_STEP, length)
		while segment + 1 < distances.size() - 1 and distances[segment + 1] < d:
			segment += 1
		if segment + 1 >= points.size():
			frames.append(Transform3D(Basis.IDENTITY, _head))
			continue
		var span := distances[segment + 1] - distances[segment]
		var pos := points[segment].lerp(points[segment + 1], clampf((d - distances[segment]) / span, 0, 1))
		var forward := (points[mini(segment + 2, points.size() - 1)] - points[maxi(segment - 1, 0)]).normalized()
		var right := Vector3.UP.cross(forward).normalized()
		var up := forward.cross(right).normalized()
		frames.append(Transform3D(Basis(right, up, forward), pos))
	return frames


func _rebuild() -> void:
	if _body_mesh == null or _tail_mesh == null:
		return
	var frames := _frames()
	var result := ArrayMesh.new()
	var body_length := maxf(0.0, length - TAIL_LENGTH)
	for surface in range(_body_mesh.get_surface_count()):
		var vertices := PackedVector3Array()
		var normals := PackedVector3Array()
		var tangents := PackedFloat32Array()
		var uvs := PackedVector2Array()
		var indices := PackedInt32Array()
		var modules := ceili(body_length / MODULE_LENGTH)
		for m in range(modules):
			var start := m * MODULE_LENGTH
			var span := minf(MODULE_LENGTH, body_length - start)
			_append_surface(_body_mesh, surface, start, span / MODULE_LENGTH, frames, vertices, normals, tangents, uvs, indices)
		_append_surface(_tail_mesh, surface, body_length, 1.0, frames, vertices, normals, tangents, uvs, indices)
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_TANGENT] = tangents
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_INDEX] = indices
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		result.surface_set_material(surface, _materials[surface])
	mesh = result


func _append_surface(source: Mesh, surface: int, start: float, scale_z: float, frames: Array[Transform3D], vertices: PackedVector3Array, normals: PackedVector3Array, tangents: PackedFloat32Array, uvs: PackedVector2Array, indices: PackedInt32Array) -> void:
	var arrays := source.surface_get_arrays(surface)
	var src_v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var src_n: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var src_uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var src_i: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var src_t: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT] if arrays[Mesh.ARRAY_TANGENT] != null else PackedFloat32Array()
	var offset := vertices.size()
	var frame_cache := {}
	for i in range(src_v.size()):
		var v := src_v[i]
		var d := start + v.z * scale_z
		var key := roundi(d * 100000.0)
		if not frame_cache.has(key):
			var f := clampf(d / FRAME_STEP, 0, frames.size() - 1)
			var a := mini(int(f), frames.size() - 2)
			frame_cache[key] = frames[a].interpolate_with(frames[a + 1], f - a)
		var frame: Transform3D = frame_cache[key]
		# Breathing fades out at the neck and tail to keep both joins fixed.
		var envelope := sin(PI * clampf(d / length, 0.0, 1.0))
		var expansion := 1.0 + 0.012 * _breath * envelope * envelope
		vertices.append(frame * Vector3(v.x * expansion, v.y * expansion, 0))
		var normal := (frame.basis * src_n[i]).normalized()
		normals.append(normal)
		var tangent := Vector3.RIGHT
		var sign_value := 1.0
		if src_t.size() == src_v.size() * 4:
			tangent = (frame.basis * Vector3(src_t[i * 4], src_t[i * 4 + 1], src_t[i * 4 + 2])).normalized()
			sign_value = src_t[i * 4 + 3]
		else:
			tangent = (frame.basis * Vector3(-v.y, v.x, 0)).normalized()
		tangents.append_array(PackedFloat32Array([tangent.x, tangent.y, tangent.z, sign_value]))
		uvs.append(Vector2(src_uv[i].x, 1.0 - d / MODULE_LENGTH))
	for index in src_i:
		indices.append(offset + index)
