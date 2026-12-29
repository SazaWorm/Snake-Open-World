extends Node3D
## Owns NPC lifetimes and resolves contacts from a single physics-tick snapshot.

const NPC := preload("res://Scenes/SnakeNpc.tscn")
const Contact := preload("res://Scripts/SnakeContactGeometry.gd")
const PlayerGeometry := preload("res://Scripts/SnakeCollisionGeometry.gd")
const Terrain := preload("res://Scripts/Terrain.gd")
const Skins := preload("res://Scripts/SnakeSkins.gd")
const PLAYER_ID := 1
@export_range(0, 20) var npc_count := 3
var active := {}
var _player_before: Dictionary
var _head_bounds: AABB
var _head_hull: Dictionary
var _section_hulls := {}
var _rng := RandomNumberGenerator.new()
var _skin_rng := RandomNumberGenerator.new()
var _last_skin := ""
@onready var player = get_node("../Snake")
@onready var player_body = get_node("../Snake/Body")
@onready var player_visual: Node3D = get_node("../Snake/Head/Visual")
@onready var decor = get_node("../World/Decorations")

func _ready() -> void:
	var shape := PlayerGeometry.head_shape() as ConvexPolygonShape3D
	var points := shape.points
	_head_bounds = AABB(points[0], Vector3.ZERO)
	for p in points:
		_head_bounds = _head_bounds.expand(p)
	_head_hull = Contact.head_hull(points, _head_bounds.get_center())
	_rng.seed = 552901
	_skin_rng.randomize()
	for i in range(npc_count):
		_spawn(i + 2)

func _player_snapshot() -> Dictionary:
	var head_pose := player_visual.global_transform * Transform3D(Basis.IDENTITY, _head_bounds.get_center())
	var head_box := Contact.convex(head_pose, _head_bounds.size * 0.5, _head_hull)
	var body = player_body
	var frames: Array[Transform3D] = body.collision_frames
	var boxes: Array = []
	if frames.size() >= 2:
		var count := mini(256, maxi(1, ceili(float(body.length) / 0.42)))
		for i in range(count):
			var a := frames[roundi(float(i) / count * (frames.size() - 1))].origin
			var b := frames[roundi(float(i + 1) / count * (frames.size() - 1))].origin
			var direction := b - a
			if direction.length_squared() < 0.000001:
				continue
			var back := direction.normalized()
			var right := Vector3.UP.cross(back).normalized()
			var basis := Basis(right, back.cross(right).normalized(), back)
			var start := PlayerGeometry.radius_at(float(body.length) * i / count, body.length).snapped(Vector2.ONE * 0.005)
			var finish := PlayerGeometry.radius_at(float(body.length) * (i + 1) / count, body.length).snapped(Vector2.ONE * 0.005)
			var section_length := snappedf(direction.length() + 0.035, 0.01)
			var key := [start, finish, section_length]
			if not _section_hulls.has(key):
				if _section_hulls.size() >= 512:
					_section_hulls.clear()
				_section_hulls[key] = Contact.section_hull(start, finish, section_length)
			var pose: Transform3D = body.global_transform * Transform3D(basis, (a + b) * 0.5)
			var radius := start.max(finish)
			boxes.append(Contact.convex(pose, Vector3(radius.x, radius.y, section_length * 0.5), _section_hulls[key]))
	return {"id": PLAYER_ID, "head": head_box, "body": boxes}

func _spawn(id: int) -> void:
	var existing: Array = [_player_snapshot()]
	for npc in active.values():
		existing.append(npc.snapshot())
	var origin: Vector2 = player._position
	for attempt in range(100):
		var angle := _rng.randf_range(-PI, PI)
		var p := origin + Vector2(cos(angle), sin(angle)) * _rng.randf_range(16.0, 30.0)
		var yaw := _rng.randf_range(-PI, PI)
		var forward := Vector2(-sin(yaw), -cos(yaw))
		var valid := true
		# Check the whole initial trail and the space immediately ahead.
		for sample in range(23):
			var d := -9.0 + float(sample) * 0.5
			var q: Vector2 = p + forward * d
			if Terrain._rim(q.x, q.y) > Terrain.PLAY_LIMIT - 3.0 or not decor.head_overlaps(q, 0.0, yaw).is_empty():
				valid = false
				break
			var center := Vector3(q.x, Terrain.height_at(q.x, q.y) + 0.25, q.y)
			var probe := Contact.box(Transform3D(Basis(Vector3.UP, yaw), center), Vector3(1.0, 0.45, 1.0))
			for other in existing:
				if Contact.swept(probe, probe, other.head, other.head):
					valid = false
					break
				for part in other.body:
					if Contact.swept(probe, probe, part, part):
						valid = false
						break
				if not valid:
					break
			if not valid:
				break
		if valid:
			var npc = NPC.instantiate()
			add_child(npc)
			_last_skin = Skins.pick(_skin_rng, _last_skin)
			npc.setup(id, p, yaw, decor, _last_skin)
			active[id] = npc
			return
	push_warning("Не удалось найти безопасное место для змеи %d" % id)

func capture_player_before() -> void:
	_player_before = _player_snapshot()

func _physics_process(delta: float) -> void:
	var after := {PLAYER_ID: _player_snapshot()}
	var before := {PLAYER_ID: _player_before if not _player_before.is_empty() else after[PLAYER_ID]}
	_player_before = {}
	for id in active:
		before[id] = active[id].snapshot()
	for id in active:
		active[id].advance(delta)
		after[id] = active[id].snapshot()
	var deaths := resolve(before, after)
	for id in deaths:
		if id == PLAYER_ID:
			get_parent().kill_player()
		elif active.has(id):
			var npc = active[id]
			npc.die()
			active.erase(id)
			npc.queue_free()

static func resolve(before: Dictionary, after: Dictionary) -> Dictionary:
	var deaths := {}
	for attacker in after:
		for defender in after:
			if attacker == defender:
				continue
			var a: Dictionary = after[attacker]
			var b: Dictionary = after[defender]
			var old_a: Dictionary = before.get(attacker, a)
			var old_b: Dictionary = before.get(defender, b)
			# Head-to-head is nonlethal for this pair during this tick.
			if Contact.swept(old_a.head, a.head, old_b.head, b.head):
				continue
			for i in range(b.body.size()):
				var part: Dictionary = b.body[i]
				var previous: Dictionary = old_b.body[mini(i, old_b.body.size() - 1)] if not old_b.body.is_empty() else part
				if Contact.swept(old_a.head, a.head, previous, part):
					deaths[attacker] = defender
					break
			if deaths.has(attacker):
				break
	return deaths
