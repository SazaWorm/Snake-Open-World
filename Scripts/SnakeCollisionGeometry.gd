extends RefCounted
## Shared collision geometry derived from the imported snake meshes.

static var _head: Shape3D
static var _tail_profile: Array[Vector2] = []

static func head_shape() -> Shape3D:
	if _head == null:
		var scene: PackedScene = load("res://Assets/Models/Snake/snake_head.glb")
		var model := scene.instantiate()
		var skin := model.find_child("Snake_Head", true, false) as MeshInstance3D
		_head = skin.mesh.create_convex_shape()
		model.free()
	return _head

static func radius_at(distance: float, total: float) -> Vector2:
	if distance <= total - 1.6:
		return Vector2(0.29, 0.225)
	if _tail_profile.is_empty():
		var scene: PackedScene = load("res://Assets/Models/Snake/snake_tail_runtime.glb")
		var model := scene.instantiate()
		var skin := model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
		for i in range(17):
			_tail_profile.append(Vector2.ZERO)
		for vertex in skin.mesh.get_faces():
			var bin := clampi(roundi(vertex.z / 1.6 * 16.0), 0, 16)
			_tail_profile[bin] = _tail_profile[bin].max(Vector2(absf(vertex.x), absf(vertex.y)))
		model.free()
	var f := clampf((distance - (total - 1.6)) / 1.6 * 16.0, 0.0, 16.0)
	var a := mini(int(f), 15)
	return _tail_profile[a].lerp(_tail_profile[a + 1], f - a)

static func section_shape(length: float, start: Vector2, end: Vector2) -> Shape3D:
	var points := PackedVector3Array()
	for ring in range(2):
		var radius := start if ring == 0 else end
		var z := (-0.5 if ring == 0 else 0.5) * length
		for i in range(12):
			var angle := TAU * i / 12.0
			points.append(Vector3(cos(angle) * maxf(radius.x, 0.015), sin(angle) * maxf(radius.y, 0.015), z))
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	return shape
