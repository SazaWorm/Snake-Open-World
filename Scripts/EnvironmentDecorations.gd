extends Node3D
## Places the new assets in spatial batches for the test world.

const Terrain := preload("res://Scripts/Terrain.gd")
const CELL := 6.0
const CHUNK := 24.0
const MAX_RADIUS := 2.5
const TREES := ["oak_01", "oak_02", "pine_01", "birch_01", "willow_01"]
const ROCKS := ["pebble_01", "field_rock_01", "boulder_01", "slab_01", "rock_cluster_01"]
const PLANTS := ["grass_patch_01", "tall_grass_01", "fern_01", "shrub_01", "daisy_01", "poppy_01", "lavender_01", "cornflower_01"]
const PROPS := ["stump_01", "fallen_log_01", "branch_01", "mushroom_01", "arch_01", "column_01", "barrel_01", "crate_01", "jug_01", "lantern_01", "cart_01"]
const BASE := "res://Assets/Models/Environment/"
const LOD := "res://Assets/Models/EnvironmentLOD/Trees/"
const SHARED_NORMAL := preload("res://Assets/Textures/Environment/forest_micro_normal.png")
const WindShader := preload("res://Shaders/VegetationWind.gdshader")
const WeatherShader := preload("res://Shaders/StoneAndBark.gdshader")

var _rng := RandomNumberGenerator.new()
var _cells := {}
var _reserved: Array[Vector3] = []
var _models := {}
var _groups := {}
var _lod_groups: Array[Dictionary] = []
var _lod_timer := 0.0
var _body := StaticBody3D.new()
var _surfaces := StaticBody3D.new()
var placed_count := 0
var _plant_batches: Array[MultiMesh] = []
var _crossables := {}
var breakables: Array = []
var _collision_cache := {}
var _head_query: Shape3D
var _wind_materials: Array[ShaderMaterial] = []
var _wind_timer := 0.0
const SnakeGeometry := preload("res://Scripts/SnakeCollisionGeometry.gd")
const Breakable := preload("res://Scripts/BreakableProp.gd")
signal rammed(material: String, sound: String)
signal bumped(sound: String)


func _ready() -> void:
	_rng.seed = 82471
	_body.name = "EnvironmentCollisions"
	_body.collision_layer = 8
	_body.collision_mask = 0
	_head_query = SnakeGeometry.head_shape()
	add_child(_body)
	_surfaces.name = "LowRockCollisions"
	_surfaces.collision_layer = 16
	_surfaces.collision_mask = 0
	add_child(_surfaces)
	for key in TREES:
		_register(key, "Trees")
	for key in ROCKS:
		_register(key, "Rocks")
	for key in PLANTS:
		_register(key, "Vegetation")
	for key in PROPS:
		_register(key, "Props")
	# A small set of landmarks makes the new assets easy to inspect near spawn.
	_place("oak_01", Vector2(-8, -5), 1.0, 2.2, 0.0)
	_place("pine_01", Vector2(8, -7), 1.0, 1.8, 0.5)
	_place("birch_01", Vector2(-12, 8), 1.0, 1.7, 1.2)
	_place("willow_01", Vector2(11, 9), 1.0, 2.2, 2.1)
	_place("arch_01", Vector2(0, -16), 1.0, 1.6, 0.0)
	_place("boulder_01", Vector2(-6, -12), 1.0, 1.5, 0.3)
	_place("cart_01", Vector2(6, 13), 1.0, 1.3, 0.8)
	_place("barrel_01", Vector2(4, -12), 1.0, 0.65, 0.0)
	_scatter_landscape()
	_flush()
	_update_lods()


func _register(key: String, category: String) -> void:
	var data := {"mesh": _load_mesh(BASE + category + "/" + key + ".glb")}
	if category == "Trees":
		data["low"] = _load_mesh(LOD + key + "_lod1.glb")
		data["distant"] = _load_mesh(LOD + key + "_lod2.glb")
	if category == "Vegetation" or category == "Trees":
		for mesh_key in data:
			_add_wind(data[mesh_key], category == "Trees")
	if key in ROCKS or key in ["fallen_log_01", "stump_01", "branch_01"]:
		_add_weathering(data.mesh, key in ROCKS)
	_models[key] = data

func _add_weathering(mesh: Mesh, stone: bool) -> void:
	for surface in range(mesh.get_surface_count()):
		var original := mesh.surface_get_material(surface) as StandardMaterial3D
		if original == null:
			continue
		var material := ShaderMaterial.new()
		material.shader = WeatherShader
		material.set_shader_parameter("base_color", original.albedo_texture)
		material.set_shader_parameter("normal_tex", original.normal_texture)
		material.set_shader_parameter("tint", original.albedo_color)
		material.set_shader_parameter("moss_amount", 0.38 if stone else 0.23)
		mesh.surface_set_material(surface, material)

func _add_wind(mesh: Mesh, tree: bool) -> void:
	for surface in range(mesh.get_surface_count()):
		var original := mesh.surface_get_material(surface) as StandardMaterial3D
		if original == null:
			continue
		if tree and original.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and not "leaf" in original.resource_name.to_lower():
			continue
		var material := ShaderMaterial.new()
		material.shader = WindShader
		material.set_shader_parameter("leaf_color", original.albedo_texture)
		material.set_shader_parameter("tint", original.albedo_color)
		material.set_shader_parameter("sway", 0.065 if tree else 0.10)
		material.set_shader_parameter("root_height", 5.0 if tree else 0.8)
		mesh.surface_set_material(surface, material)
		_wind_materials.append(material)

func _scatter_landscape() -> void:
	# Groves favor low, moist ground. Ridges remain open.
	for grove in range(18):
		var centre := _random_point()
		var best := Terrain.height_at(centre.x, centre.y)
		for attempt in range(5):
			var candidate := _random_point()
			var h := Terrain.height_at(candidate.x, candidate.y)
			if h < best:
				centre = candidate
				best = h
		var species: String = ["willow_01", "birch_01", "oak_01"][grove % 3]
		for j in range(_rng.randi_range(5, 10)):
			var p := centre + Vector2.from_angle(_rng.randf_range(0, TAU)) * _rng.randf_range(1.5, 9.0)
			_place(species if j % 4 else "oak_02", p, _rng.randf_range(.75, 1.30), 2.1, _rng.randf_range(0, TAU))
		_plant_patch(centre, true)
	for i in range(32):
		var p := _random_point()
		_place(TREES[_rng.randi_range(0, 4)], p, _rng.randf_range(.85, 1.3), 2.2, _rng.randf_range(0, TAU))
	for outcrop in range(24):
		var centre := _random_point()
		for attempt in range(4):
			var p := _random_point()
			if Terrain.surface_at(p.x, p.y).y > Terrain.surface_at(centre.x, centre.y).y:
				centre = p
		for j in range(_rng.randi_range(3, 7)):
			var p := centre + Vector2.from_angle(_rng.randf_range(0, TAU)) * _rng.randf_range(1, 5)
			_place(ROCKS[_rng.randi_range(0, 4)], p, _rng.randf_range(.65, 1.4), .85, _rng.randf_range(0, TAU))
	for i in range(45):
		_place(PROPS[_rng.randi_range(0, 9)], _random_point(), _rng.randf_range(.8, 1.1), 1.0, _rng.randf_range(0, TAU))
	for i in range(120):
		_plant_patch(_random_point(), false)
	# Denser meadow islands leave open corridors between groves and outcrops.
	for patch in range(90):
		var centre := _random_point()
		var surface := Terrain.surface_at(centre.x, centre.y)
		if surface.y > 0.45 or surface.x > 0.55:
			continue
		for blade in range(_rng.randi_range(14, 25)):
			var p := centre + Vector2.from_angle(_rng.randf_range(0, TAU)) * _rng.randf_range(0.2, 3.2)
			if Terrain._rim(p.x, p.y) < 63 and is_clear(p, 0.15):
				_add_visual("grass_patch_01", p, _rng.randf_range(0.65, 1.15), _rng.randf_range(0, TAU))

func _plant_patch(centre: Vector2, moist: bool) -> void:
	if Terrain.surface_at(centre.x, centre.y).y > 0.7:
		return
	var choices := ["fern_01", "shrub_01", "lavender_01", "daisy_01"] if moist else ["grass_patch_01", "tall_grass_01", "grass_patch_01", "poppy_01", "cornflower_01"]
	var key: String = choices[_rng.randi_range(0, choices.size() - 1)]
	for j in range(_rng.randi_range(5, 12)):
		var p := centre + Vector2.from_angle(_rng.randf_range(0, TAU)) * _rng.randf_range(0.3, 4.2)
		if absf(p.x) < 66 and absf(p.y) < 66 and is_clear(p, .2):
			_add_visual(key, p, _rng.randf_range(.65, 1.35), _rng.randf_range(0, TAU))


func _load_mesh(path: String) -> Mesh:
	var node: Node = (load(path) as PackedScene).instantiate()
	var mesh: Mesh = (node.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	# The exported micro-normal PNGs are byte-identical across these assets.
	for surface in range(mesh.get_surface_count()):
		var material := mesh.surface_get_material(surface) as StandardMaterial3D
		if material != null and material.normal_enabled:
			material.normal_texture = SHARED_NORMAL
			if "/Rocks/" in path:
				material.roughness = 0.92
				material.normal_scale = 0.65
			elif "/Vegetation/" in path:
				material.roughness = 0.68
				material.normal_scale = 0.25
			elif "/Props/" in path:
				material.roughness = 0.86 if "arch_" in path or "column_" in path else 0.71
	node.free()
	return mesh


func _scatter(keys: Array, amount: int, scales: Vector2, spacing: float) -> void:
	for i in range(amount):
		var key: String = keys[_rng.randi_range(0, keys.size() - 1)]
		var scale_factor := _rng.randf_range(scales.x, scales.y)
		_place(key, _random_point(), scale_factor, spacing * scale_factor, _rng.randf_range(0, TAU))


func _random_point() -> Vector2:
	var p := Vector2(_rng.randf_range(-62, 62), _rng.randf_range(-62, 62))
	while p.length() < 6.0:
		p = Vector2(_rng.randf_range(-62, 62), _rng.randf_range(-62, 62))
	return p


func _place(key: String, p: Vector2, scale_factor: float, spacing: float, angle: float) -> void:
	if Terrain._rim(p.x, p.y) > 65.0:
		return
	if key in ROCKS or key in PROPS:
		var bounds: AABB = _models[key].mesh.get_aabb()
		var footprint := maxf(Vector2(bounds.position.x, bounds.position.z).length(), Vector2(bounds.end.x, bounds.end.z).length())
		spacing = maxf(spacing, footprint * scale_factor + 0.25)
	for other in _reserved:
		if p.distance_squared_to(Vector2(other.x, other.y)) < pow(spacing + other.z, 2):
			return
	if p.length() < 5.0:
		return
	_reserved.append(Vector3(p.x, p.y, spacing))
	if key in ["barrel_01", "crate_01", "jug_01", "pebble_01", "lantern_01"]:
		var prop = Breakable.new()
		add_child(prop)
		var prop_radius := maxf(_collision_radius(key), .35)
		prop.setup(_models[key].mesh, key, Vector3(p.x, Terrain.height_at(p.x, p.y), p.y), scale_factor, angle, prop_radius)
		breakables.append(prop)
		_add_obstacle(p, prop_radius * scale_factor)
		return
	_add_visual(key, p, scale_factor, angle)
	var radius := _collision_radius(key) * scale_factor
	if radius > 0:
		if key == "arch_01":
			var side := Vector2(cos(angle), -sin(angle)) * .92 * scale_factor
			_add_obstacle(p + side, .4 * scale_factor)
			_add_obstacle(p - side, .4 * scale_factor)
		else:
			_add_obstacle(p, radius)
		var low: bool = key in ["slab_01", "field_rock_01"] and _models[key].mesh.get_aabb().size.y * scale_factor <= 0.6
		_add_collision(key, p, scale_factor, angle, low)
		if low:
			_crossables[_cell_at(p)] = true

## Returns the height needed above a nearby traversable surface.
func crossing_height(p: Vector2, _margin: float, yaw := 0.0) -> float:
	var cell := _cell_at(p)
	var nearby := false
	for y in range(cell.y - 1, cell.y + 2):
		for x in range(cell.x - 1, cell.x + 2):
			if _crossables.has(Vector2i(x, y)):
				nearby = true
				break
	if not nearby:
		return 0.0
	var height := 0.0
	var basis := Basis(Vector3.UP, yaw)
	for local in [Vector3(0, 0, -0.94), Vector3(0, 0, -0.70), Vector3(0, 0, -0.4), Vector3.ZERO, Vector3(0.3, 0, -0.3), Vector3(-0.3, 0, -0.3)]:
		var offset: Vector3 = basis * local
		var x := p.x + offset.x
		var z := p.y + offset.z
		var ground := Terrain.height_at(x, z)
		var ray := PhysicsRayQueryParameters3D.create(Vector3(x, ground + 1.5, z), Vector3(x, ground - 0.1, z), 16)
		var hit := get_world_3d().direct_space_state.intersect_ray(ray)
		if not hit.is_empty():
			height = maxf(height, clampf(float(hit.position.y) - ground + 0.015, 0.0, 0.65))
	return height

## Ignore traversable rocks and broken props in the movement clearance check.
func head_overlaps(p: Vector2, elevation: float, yaw: float) -> Array[Dictionary]:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _head_query
	query.collision_mask = 24
	var orientation := Basis(Vector3.UP, yaw)
	query.transform = Transform3D(orientation, Vector3(p.x, Terrain.height_at(p.x, p.y) + .28 + elevation, p.y))
	return get_world_3d().direct_space_state.intersect_shape(query, 16)

func movement_clear(p: Vector2, elevation: float, _radius: float, speed: float, yaw := 0.0) -> bool:
	var hits := head_overlaps(p, elevation, yaw)
	for hit in hits:
		var collider: Node = hit.collider
		var prop := collider.get_parent()
		if prop != null and prop.has_method("try_break"):
			if prop.try_break(speed):
				rammed.emit(["wood", "stone", "fragile", "metal"][prop.material_type], prop.destruction_sound)
				_remove_obstacle(Vector2(prop.position.x, prop.position.z))
				continue
			if prop.can_play_bump():
				bumped.emit(prop.collision_sound)
		return false
	return true

## Find nearby surfaces and leave a smooth approach for the head.
func desired_crossing_height(p: Vector2, yaw := 0.0) -> float:
	return crossing_height(p, 0.0, yaw)

func _remove_obstacle(p: Vector2) -> void:
	var cell := _cell_at(p)
	var entries: Array = _cells.get(cell, [])
	for i in range(entries.size() - 1, -1, -1):
		var item: Vector3 = entries[i]
		if Vector2(item.x, item.y).is_equal_approx(p):
			entries.remove_at(i)


func _add_visual(key: String, p: Vector2, scale_factor: float, angle: float) -> void:
	var chunk := Vector2i(floori(p.x / CHUNK), floori(p.y / CHUNK))
	if not _groups.has(key):
		_groups[key] = {}
	if not _groups[key].has(chunk):
		_groups[key][chunk] = []
	var transform := _visual_transform(key, p, scale_factor, angle)
	_groups[key][chunk].append(transform)
	placed_count += 1

func _visual_transform(key: String, p: Vector2, scale_factor: float, angle: float) -> Transform3D:
	var bottom: float = _models[key].mesh.get_aabb().position.y
	var inset := .008 if key in PLANTS else (.045 if key in ROCKS else .02)
	var origin := Vector3(p.x, Terrain.height_at(p.x, p.y) - (bottom + inset) * scale_factor, p.y)
	var slope := 0.0
	if key in PLANTS:
		slope = .25 if key == "shrub_01" else .85
	elif key in ROCKS:
		slope = 1.0 if key == "slab_01" or key == "pebble_01" else .55
	elif key == "fallen_log_01" or key == "branch_01":
		slope = .8
	var normal := Vector3.UP.lerp(Terrain.normal_at(p.x, p.y), slope).normalized()
	var basis := (Basis(Quaternion(Vector3.UP, normal)) * Basis(Vector3.UP, angle)).scaled_local(Vector3.ONE * scale_factor)
	return Transform3D(basis, origin)


func _collision_radius(key: String) -> float:
	if key in TREES:
		return .34 if key != "birch_01" else .19
	match key:
		"pebble_01": return .25
		"field_rock_01": return .68
		"boulder_01": return 1.25
		"slab_01", "rock_cluster_01": return .88
		"arch_01", "cart_01", "fallen_log_01": return 1.15
		"branch_01": return .32
		"mushroom_01": return 0.0
		"stump_01", "column_01", "barrel_01", "crate_01": return .5
	return 0.0


func _add_collision(key: String, p: Vector2, s: float, angle: float, low := false) -> void:
	if not _collision_cache.has(key):
		var mesh: Mesh = _models[key].mesh
		if key in TREES:
			# Fit the lower trunk, excluding branches and foliage.
			var points := PackedVector3Array()
			for vertex in mesh.get_faces():
				if vertex.y < 2.8 and Vector2(vertex.x, vertex.z).length() < 0.8:
					points.append(vertex)
			var trunk := ConvexPolygonShape3D.new()
			trunk.points = points
			_collision_cache[key] = trunk
		elif key in ["boulder_01", "field_rock_01", "slab_01", "fallen_log_01", "stump_01"]:
			_collision_cache[key] = mesh.create_convex_shape()
		else:
			_collision_cache[key] = mesh.create_trimesh_shape()
	var collision := CollisionShape3D.new()
	collision.shape = _collision_cache[key]
	collision.transform = _visual_transform(key, p, s, angle)
	(_surfaces if low else _body).add_child(collision)


func _add_obstacle(p: Vector2, radius: float) -> void:
	var cell := _cell_at(p)
	if not _cells.has(cell):
		_cells[cell] = []
	_cells[cell].append(Vector3(p.x, p.y, radius))


func _cell_at(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / CELL), floori(p.y / CELL))


func is_clear(p: Vector2, radius: float) -> bool:
	var cell := _cell_at(p)
	var reach := ceili((radius + MAX_RADIUS) / CELL)
	for y in range(cell.y - reach, cell.y + reach + 1):
		for x in range(cell.x - reach, cell.x + reach + 1):
			for obstacle: Vector3 in _cells.get(Vector2i(x, y), []):
				if p.distance_squared_to(Vector2(obstacle.x, obstacle.y)) < pow(obstacle.z + radius, 2):
					return false
	return true


func _batch(mesh: Mesh, transforms: Array, shadows: bool, variation: bool = false) -> MultiMeshInstance3D:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = variation
	multi.mesh = mesh
	multi.instance_count = transforms.size()
	for i in range(transforms.size()):
		multi.set_instance_transform(i, transforms[i])
		if variation:
			var p: Vector3 = transforms[i].origin
			var t := 0.5 + 0.5 * sin(p.x * 1.71 + p.z * 2.43)
			multi.set_instance_color(i, Color(.91 + .09 * t, .94 + .06 * t, .88 + .12 * t))
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = multi
	if not shadows:
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
	return instance


func _flush() -> void:
	for key: String in _groups:
		for chunk: Vector2i in _groups[key]:
			var transforms: Array = _groups[key][chunk]
			var varied := key in PLANTS or key in TREES or key in ROCKS
			var near := _batch(_models[key].mesh, transforms, key not in PLANTS, varied)
			if key in PLANTS:
				_plant_batches.append(near.multimesh)
				near.visibility_range_end = 60.0
			if key in TREES:
				var middle := _batch(_models[key].low, transforms, true, true)
				var far := _batch(_models[key].distant, transforms, false, true)
				_lod_groups.append({"near": near, "middle": middle, "far": far, "level": -1, "center": Vector3((chunk.x + .5) * CHUNK, 0, (chunk.y + .5) * CHUNK)})

func set_plant_density(density: float) -> void:
	for batch in _plant_batches:
		batch.visible_instance_count = roundi(batch.instance_count * clampf(density, 0.0, 1.0))


func _process(delta: float) -> void:
	_wind_timer += delta
	if _wind_timer >= 0.12:
		_wind_timer = 0.0
		var head := get_node_or_null("../../Snake/Head") as Node3D
		if head != null:
			for material in _wind_materials:
				material.set_shader_parameter("snake_position", head.global_position)
	_lod_timer += delta
	if _lod_timer >= .2:
		_lod_timer = 0.0
		_update_lods()


func _update_lods() -> void:
	var camera := get_viewport().get_camera_3d()
	var p := camera.global_position if camera != null else Vector3.ZERO
	for group in _lod_groups:
		var distance: float = p.distance_to(group.center)
		var level: int = group.level
		if level < 0:
			level = 0 if distance < 22.0 else (1 if distance < 46.0 else 2)
		elif level == 0 and distance > 24.0:
			level = 1 if distance < 50.0 else 2
		elif level == 1:
			if distance < 20.0:
				level = 0
			elif distance > 50.0:
				level = 2
		elif level == 2 and distance < 42.0:
			level = 0 if distance < 20.0 else 1
		group.level = level
		group.near.visible = level == 0
		group.middle.visible = level == 1
		group.far.visible = level == 2
