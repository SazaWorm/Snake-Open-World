extends MeshInstance3D
## История головы хранится с постоянным шагом вдоль траектории.

const Terrain := preload("res://Scripts/Terrain.gd")
const STEP := 0.14
const SIDES := 12
const RADIUS := 0.31
var length := 5.4
var target_length := 5.4
var _trail: Array[Vector3] = []
var _head := Vector3.ZERO


func initialize(head_position: Vector3) -> void:
	_head = head_position
	_trail.clear()
	for i in range(ceili((length + 12.0) / STEP) + 1):
		var z := head_position.z + i * STEP
		_trail.append(Vector3(head_position.x, Terrain.height_at(head_position.x, z) + 0.48, z))
	_rebuild()


func record(head_position: Vector3, delta: float) -> void:
	var old_length := length
	var unchanged := _head.is_equal_approx(head_position)
	_head = head_position
	length = move_toward(length, target_length, delta * 1.8)
	if unchanged and is_equal_approx(old_length, length):
		return
	var last := _trail[0]
	var gap := last.distance_to(_head)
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


func shrink(amount: float) -> void:
	target_length = maxf(5.4, target_length - maxf(amount, 0.0))


func _rebuild() -> void:
	var points: Array[Vector3] = [_head]
	var traveled := 0.0
	var previous := _head
	for point in _trail:
		var segment := previous.distance_to(point)
		if segment < 0.0001:
			continue
		if traveled + segment >= length:
			points.append(previous.lerp(point, (length - traveled) / segment))
			break
		points.append(point)
		traveled += segment
		previous = point
	if points.size() < 3:
		return
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	for i in range(points.size()):
		var tangent := (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		var right := tangent.cross(Vector3.UP).normalized()
		var up := right.cross(tangent).normalized()
		var fraction := float(i) / float(points.size() - 1)
		var taper := 1.0 - smoothstep(0.65, 1.0, fraction) * 0.96
		for j in range(SIDES):
			var angle := TAU * float(j) / SIDES
			var normal := right * cos(angle) + up * sin(angle)
			vertices.append(points[i] + normal * RADIUS * taper)
			normals.append(normal)
			if i > 0:
				var a := (i - 1) * SIDES + j
				var b := (i - 1) * SIDES + (j + 1) % SIDES
				var c := i * SIDES + j
				var d := i * SIDES + (j + 1) % SIDES
				indices.append_array(PackedInt32Array([a, b, c, b, d, c]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var tube := ArrayMesh.new()
	tube.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh = tube
