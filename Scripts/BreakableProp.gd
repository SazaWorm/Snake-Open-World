extends Node3D
## A single prop with an independent visual and collider.

@export_enum("Wood", "Stone", "Fragile", "Metal") var material_type := 0
@export var destructible := true
@export var required_speed := 6.8
@export var durability := 20.0
@export var debris_lifetime := 2.2
@export var collision_sound := "wood"
@export var destruction_sound := "wood"
@export var effect_set := "wood"
var height := 0.85
var broken := false
var _last_bump := -1000
static var _hulls := {}
var _visual := MeshInstance3D.new()
var _solid := StaticBody3D.new()

func setup(mesh: Mesh, key: String, point: Vector3, scale_factor: float, angle: float, radius: float) -> void:
	position = point
	rotation.y = angle
	height = 0.85 * scale_factor
	if key == "jug_01":
		material_type = 2
		collision_sound = "fragile"
		destruction_sound = "fragile"
		effect_set = "fragile"
		durability = 12.0
		required_speed = 5.8
	elif key == "pebble_01":
		material_type = 1
		collision_sound = "stone"
		destruction_sound = "stone"
		effect_set = "stone"
		required_speed = 8.5
		durability = 32.0
		height = 0.45 * scale_factor
	elif key == "lantern_01":
		material_type = 3
		collision_sound = "metal"
		destruction_sound = "metal"
		effect_set = "metal"
		required_speed = 9.0
		durability = 36.0
	_visual.mesh = mesh
	_visual.scale = Vector3.ONE * scale_factor
	_visual.position.y = -mesh.get_aabb().position.y * scale_factor
	add_child(_visual)
	var mesh_id := mesh.get_instance_id()
	if not _hulls.has(mesh_id):
		_hulls[mesh_id] = mesh.create_convex_shape()
	var convex: Shape3D = _hulls[mesh_id]
	var collider := CollisionShape3D.new()
	collider.shape = convex
	collider.scale = Vector3.ONE * scale_factor
	collider.position.y = _visual.position.y
	_solid.collision_layer = 8
	_solid.collision_mask = 0
	add_child(_solid)
	_solid.add_child(collider)

func matches(point: Vector2) -> bool:
	return Vector2(position.x, position.z).distance_squared_to(point) < 0.01

func can_play_bump() -> bool:
	var now := Time.get_ticks_msec()
	if now - _last_bump < 450:
		return false
	_last_bump = now
	return true

func try_break(speed: float) -> bool:
	if broken or not destructible or speed < required_speed or speed * speed * 0.5 < durability:
		return false
	broken = true
	_visual.hide()
	_solid.collision_layer = 0
	_solid.collision_mask = 0
	_spawn_debris()
	return true

func _spawn_debris() -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var colors := {"wood": Color(0.48, 0.25, 0.09), "stone": Color(0.42, 0.42, 0.39), "fragile": Color(0.62, 0.35, 0.19), "metal": Color(0.42, 0.46, 0.5)}
	var mat := StandardMaterial3D.new()
	mat.albedo_color = colors.get(effect_set, Color.BROWN)
	mat.roughness = 0.78
	var dust := CPUParticles3D.new()
	dust.emitting = false
	dust.one_shot = true
	dust.amount = 14
	dust.lifetime = 0.65
	dust.explosiveness = 1.0
	dust.direction = Vector3.UP
	dust.spread = 75.0
	dust.initial_velocity_min = 1.0
	dust.initial_velocity_max = 2.8
	dust.gravity = Vector3(0, -2.5, 0)
	dust.mesh = SphereMesh.new()
	(dust.mesh as SphereMesh).radius = 0.035
	(dust.mesh as SphereMesh).height = 0.07
	(dust.mesh as SphereMesh).material = mat
	add_child(dust)
	dust.position.y = height * 0.5
	dust.emitting = true
	get_tree().create_timer(1.0).timeout.connect(dust.queue_free)
	for i in range(9):
		var piece := RigidBody3D.new()
		piece.mass = 0.08
		piece.collision_layer = 0
		piece.collision_mask = 25
		var shape := BoxShape3D.new()
		shape.size = Vector3(0.07, 0.08, 0.26) * rng.randf_range(0.65, 1.4)
		if effect_set != "wood":
			shape.size = Vector3.ONE * rng.randf_range(0.07, 0.15)
		var collider := CollisionShape3D.new()
		collider.shape = shape
		piece.add_child(collider)
		var visual := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = shape.size
		mesh.material = mat
		visual.mesh = mesh
		piece.add_child(visual)
		add_child(piece)
		piece.position = Vector3(0, height * 0.6, 0)
		piece.linear_velocity = Vector3(rng.randf_range(-2.5, 2.5), rng.randf_range(2.0, 4.5), rng.randf_range(-2.5, 2.5))
		piece.angular_velocity = Vector3(rng.randf(), rng.randf(), rng.randf()) * 12
		var timer := get_tree().create_timer(debris_lifetime)
		timer.timeout.connect(piece.queue_free)
