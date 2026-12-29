extends RefCounted
## Oriented boxes and continuous separating-axis tests for snake contacts.

static func box(pose: Transform3D, half: Vector3) -> Dictionary:
	return {"pose": pose.orthonormalized(), "half": half}

static func convex(pose: Transform3D, half: Vector3, hull: Dictionary) -> Dictionary:
	return {"pose": pose.orthonormalized(), "half": half, "hull": hull}

static func _direction_key(v: Vector3) -> Vector3:
	var d := v.normalized()
	if d.x < -0.00001 or (absf(d.x) <= 0.00001 and d.y < -0.00001) or (absf(d.x) <= 0.00001 and absf(d.y) <= 0.00001 and d.z < 0):
		d = -d
	return d.snapped(Vector3.ONE * 0.001)

static func hull_from_faces(faces: PackedVector3Array) -> Dictionary:
	var vertices := {}
	var normals := {}
	var edges := {}
	for i in range(0, faces.size() - 2, 3):
		var a := faces[i]
		var b := faces[i + 1]
		var c := faces[i + 2]
		for v in [a, b, c]:
			vertices[v.snapped(Vector3.ONE * 0.00001)] = v
		var normal := (b - a).cross(c - a)
		if normal.length_squared() > 0.0000000001:
			normals[_direction_key(normal)] = normal.normalized()
		for edge in [b - a, c - b, a - c]:
			if edge.length_squared() > 0.0000000001:
				edges[_direction_key(edge)] = edge.normalized()
	return {"points": vertices.values(), "normals": normals.values(), "edges": edges.values()}

static func head_hull(points: PackedVector3Array, center: Vector3) -> Dictionary:
	# Support samples keep the detailed source head's silhouette inexpensive to test.
	var selected := {}
	for x in range(-2, 3):
		for y in range(-2, 3):
			for z in range(-2, 3):
				if maxi(absi(x), maxi(absi(y), absi(z))) != 2:
					continue
				var direction := Vector3(x, y, z).normalized()
				var best := -INF
				var point := Vector3.ZERO
				for p in points:
					var score := p.dot(direction)
					if score > best:
						best = score
						point = p
				selected[point] = point - center
	var shape := ConvexPolygonShape3D.new()
	shape.points = PackedVector3Array(selected.values())
	return hull_from_faces(shape.get_debug_mesh().get_faces())

static func section_hull(start: Vector2, finish: Vector2, length: float) -> Dictionary:
	var rings: Array = [[], []]
	for ring in range(2):
		var radius: Vector2 = start if ring == 0 else finish
		for i in range(12):
			var angle := TAU * i / 12.0
			rings[ring].append(Vector3(cos(angle) * radius.x, sin(angle) * radius.y, (-0.5 if ring == 0 else 0.5) * length))
	var faces := PackedVector3Array()
	for i in range(12):
		var j := (i + 1) % 12
		faces.append_array(PackedVector3Array([rings[0][i], rings[0][j], rings[1][j], rings[0][i], rings[1][j], rings[1][i]]))
	for i in range(1, 11):
		for ring in range(2):
			faces.append_array(PackedVector3Array([rings[ring][0], rings[ring][i], rings[ring][i + 1]]))
	return hull_from_faces(faces)

static func _convex_sweep(poly0: Dictionary, poly1: Dictionary, box0: Dictionary, box1: Dictionary, lo: float, hi: float) -> bool:
	var middle := (lo + hi) * 0.5
	var pp: Transform3D = poly0.pose.interpolate_with(poly1.pose, middle)
	var bp: Transform3D = box0.pose.interpolate_with(box1.pose, middle)
	var start: Vector3 = poly0.pose.origin.lerp(poly1.pose.origin, lo) - box0.pose.origin.lerp(box1.pose.origin, lo)
	var finish: Vector3 = poly0.pose.origin.lerp(poly1.pose.origin, hi) - box0.pose.origin.lerp(box1.pose.origin, hi)
	var velocity := finish - start
	var box_axes: Array[Vector3] = [bp.basis.x, bp.basis.y, bp.basis.z]
	var axes: Array[Vector3] = box_axes.duplicate()
	for normal in poly0.hull.normals:
		axes.append(pp.basis * normal)
	for edge in poly0.hull.edges:
		var world_edge: Vector3 = pp.basis * edge
		for axis in box_axes:
			var cross := world_edge.cross(axis)
			if cross.length_squared() > 0.000001:
				axes.append(cross.normalized())
	var enter := 0.0
	var leave := 1.0
	var inverse := pp.basis.transposed()
	for axis in axes:
		var local := inverse * axis
		var low := INF
		var high := -INF
		for point in poly0.hull.points:
			var projection: float = local.dot(point)
			low = minf(low, projection)
			high = maxf(high, projection)
		var radius := _radius(box0, axis, bp.basis)
		var offset := start.dot(axis)
		var motion := velocity.dot(axis)
		if absf(motion) < 0.000001:
			if low + offset > radius or high + offset < -radius:
				return false
		else:
			var t0 := (-radius - high - offset) / motion
			var t1 := (radius - low - offset) / motion
			enter = maxf(enter, minf(t0, t1))
			leave = minf(leave, maxf(t0, t1))
			if enter > leave:
				return false
	return true

static func _radius(box_data: Dictionary, axis: Vector3, basis: Basis) -> float:
	var h: Vector3 = box_data.half
	return absf(axis.dot(basis.x)) * h.x + absf(axis.dot(basis.y)) * h.y + absf(axis.dot(basis.z)) * h.z

static func _overlap_sweep(a0: Dictionary, a1: Dictionary, b0: Dictionary, b1: Dictionary, lo: float, hi: float) -> bool:
	var ap: Transform3D = a0.pose.interpolate_with(a1.pose, (lo + hi) * 0.5)
	var bp: Transform3D = b0.pose.interpolate_with(b1.pose, (lo + hi) * 0.5)
	var start: Vector3 = a0.pose.origin.lerp(a1.pose.origin, lo) - b0.pose.origin.lerp(b1.pose.origin, lo)
	var finish: Vector3 = a0.pose.origin.lerp(a1.pose.origin, hi) - b0.pose.origin.lerp(b1.pose.origin, hi)
	var velocity := finish - start
	var axes: Array[Vector3] = [ap.basis.x, ap.basis.y, ap.basis.z, bp.basis.x, bp.basis.y, bp.basis.z]
	for a in [ap.basis.x, ap.basis.y, ap.basis.z]:
		for b in [bp.basis.x, bp.basis.y, bp.basis.z]:
			var cross: Vector3 = a.cross(b)
			if cross.length_squared() > 0.000001:
				axes.append(cross.normalized())
	var enter := 0.0
	var leave := 1.0
	for axis in axes:
		var radius := _radius(a0, axis, ap.basis) + _radius(b0, axis, bp.basis)
		var origin := start.dot(axis)
		var speed := velocity.dot(axis)
		if absf(speed) < 0.000001:
			if absf(origin) > radius:
				return false
		else:
			var t0 := (-radius - origin) / speed
			var t1 := (radius - origin) / speed
			enter = maxf(enter, minf(t0, t1))
			leave = minf(leave, maxf(t0, t1))
			if enter > leave:
				return false
	return true

static func swept(a0: Dictionary, a1: Dictionary, b0: Dictionary, b1: Dictionary) -> bool:
	var a_start: Transform3D = a0.pose
	var a_end: Transform3D = a1.pose
	var b_start: Transform3D = b0.pose
	var b_end: Transform3D = b1.pose
	var bound: float = a0.half.length() + b0.half.length()
	var relative_start := a_start.origin - b_start.origin
	var relative_end := a_end.origin - b_end.origin
	var nearest := relative_start
	if relative_start.distance_squared_to(relative_end) > 0.00000001:
		nearest = Geometry3D.get_closest_point_to_segment(Vector3.ZERO, relative_start, relative_end)
	if nearest.length_squared() > bound * bound:
		return false
	var angle := maxf(a_start.basis.get_rotation_quaternion().angle_to(a_end.basis.get_rotation_quaternion()),
		b_start.basis.get_rotation_quaternion().angle_to(b_end.basis.get_rotation_quaternion()))
	var steps := maxi(1, ceili(angle / 0.04))
	for i in range(steps):
		var lo := float(i) / steps
		var hi := float(i + 1) / steps
		# Only the player uses a convex proxy. Two distinct players cannot meet.
		if a0.has("hull") and not b0.has("hull"):
			if _convex_sweep(a0, a1, b0, b1, lo, hi):
				return true
		elif b0.has("hull") and not a0.has("hull"):
			if _convex_sweep(b0, b1, a0, a1, lo, hi):
				return true
		elif _overlap_sweep(a0, a1, b0, b1, lo, hi):
			return true
	return false
