extends Node3D
## Pooled convex sections follow the rendered trail and its tapered profile.

const Geometry := preload("res://Scripts/SnakeCollisionGeometry.gd")
const MAX_CAPSULES := 256
var _bodies: Array[AnimatableBody3D] = []
var _head: AnimatableBody3D
var _shapes := {}
var _revision := -1

func _ready() -> void:
	_head = _make_body(Geometry.head_shape())

func _make_body(shape: Shape3D) -> AnimatableBody3D:
	var body := AnimatableBody3D.new()
	body.sync_to_physics = false
	body.collision_layer = 4
	body.collision_mask = 0
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	add_child(body)
	return body

func update_trail(head: Node3D, frames: Array[Transform3D], total: float, revision: int) -> void:
	var visual := head.get_node("Visual") as Node3D
	_head.global_transform = visual.global_transform
	if revision == _revision:
		return
	_revision = revision
	if frames.size() < 2:
		return
	var count := mini(MAX_CAPSULES, maxi(1, ceili(total / 0.42)))
	while _bodies.size() < count:
		_bodies.append(_make_body(null))
	for i in range(_bodies.size()):
		var body := _bodies[i]
		if i >= count:
			body.collision_layer = 0
			continue
		body.collision_layer = 4
		var a := frames[roundi(float(i) / count * (frames.size() - 1))].origin
		var b := frames[roundi(float(i + 1) / count * (frames.size() - 1))].origin
		var direction := b - a
		if direction.length_squared() < 0.00001:
			continue
		var collider := body.get_child(0) as CollisionShape3D
		var start := Geometry.radius_at(total * float(i) / count, total)
		var end := Geometry.radius_at(total * float(i + 1) / count, total)
		var length := snappedf(direction.length() + 0.035, 0.04)
		start = start.snapped(Vector2.ONE * 0.01)
		end = end.snapped(Vector2.ONE * 0.01)
		var key := Vector4(start.x, start.y, end.x, end.y)
		var cache_key := [key, length]
		if not _shapes.has(cache_key):
			if _shapes.size() > 512:
				_shapes.clear()
			_shapes[cache_key] = Geometry.section_shape(length, start, end)
		if collider.shape != _shapes[cache_key]:
			collider.shape = _shapes[cache_key]
		var forward := direction.normalized()
		var right := Vector3.UP.cross(forward).normalized()
		var basis := Basis(right, forward.cross(right).normalized(), forward)
		body.global_transform = Transform3D(basis, (a + b) * 0.5)
