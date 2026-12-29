extends RefCounted
## Shared catalogue. GLB resources are loaded lazily and retained by skin ID.

const DEFAULT_ID := "emerald"
const HEAD_BLEND := preload("res://Shaders/SnakeHeadBlend.gdshader")
const ENTRIES := [
	{"id":"emerald", "name":"Emerald · Изумруд", "asset":"01_Emerald"},
	{"id":"crimson", "name":"Crimson · Багрянец", "asset":"02_Crimson"},
	{"id":"azure", "name":"Azure · Лазурь", "asset":"03_Azure"},
	{"id":"golden", "name":"Golden · Золото", "asset":"04_Golden"},
	{"id":"obsidian", "name":"Obsidian · Обсидиан", "asset":"05_Obsidian"},
	{"id":"ivory", "name":"Ivory · Слоновая кость", "asset":"06_Ivory"},
	{"id":"violet", "name":"Violet · Фиолет", "asset":"07_Violet"},
	{"id":"copper", "name":"Copper · Медь", "asset":"08_Copper"},
]
static var _cache := {}
static var _head_material_cache := {}

static func entry(id: String) -> Dictionary:
	for item in ENTRIES:
		if item.id == id:
			return item
	return {}

static func valid_id(value: Variant) -> String:
	if value is String and not entry(value).is_empty():
		return value
	return DEFAULT_ID

static func preview_path(item: Dictionary) -> String:
	return "res://Assets/SnakeSkins/Previews/%s.webp" % item.asset

static func pick(rng: RandomNumberGenerator, previous := "") -> String:
	# Uniform selection, excluding the previous spawn when possible.
	var excluded := -1
	for i in range(ENTRIES.size()):
		if ENTRIES[i].id == previous:
			excluded = i
			break
	if excluded < 0 or ENTRIES.size() < 2:
		return ENTRIES[rng.randi_range(0, ENTRIES.size() - 1)].id
	var index := rng.randi_range(0, ENTRIES.size() - 2)
	if index >= excluded:
		index += 1
	return ENTRIES[index].id

static func resources(id: String) -> Dictionary:
	id = valid_id(id)
	if _cache.has(id):
		return _cache[id]
	var item := entry(id)
	var folder := "res://Assets/SnakeSkins/Templates/Snake_%s/" % item.asset
	var head_scene := load(folder + "head.glb") as PackedScene
	var body_scene := load(folder + "body.glb") as PackedScene
	var tail_scene := load(folder + "tail.glb") as PackedScene
	if head_scene == null or body_scene == null or tail_scene == null:
		push_error("Не удалось загрузить скин: " + id)
		if id != DEFAULT_ID:
			return resources(DEFAULT_ID)
		return {}
	var instance := body_scene.instantiate()
	var mesh := instance.find_child("Snake_Body_Section", true, false) as MeshInstance3D
	var materials: Array[StandardMaterial3D] = []
	var body_mesh: Mesh
	if mesh != null:
		body_mesh = mesh.mesh
		for surface in range(mesh.mesh.get_surface_count()):
			materials.append(mesh.get_active_material(surface) as StandardMaterial3D)
	instance.free()
	var tail_instance := tail_scene.instantiate()
	var tail_node := tail_instance.find_children("*", "MeshInstance3D", true, false)
	var tail_mesh: Mesh = (tail_node[0] as MeshInstance3D).mesh if not tail_node.is_empty() else null
	tail_instance.free()
	if materials.is_empty() or tail_mesh == null:
		push_error("Нет материалов тела для скина: " + id)
		return {}
	var result := {"head": head_scene, "body_mesh": body_mesh, "tail_mesh": tail_mesh, "body_materials": materials}
	_cache[id] = result
	return result

static func shade_head(model: Node3D, materials: Array, shared_key := "") -> Array[ShaderMaterial]:
	var result: Array[ShaderMaterial] = []
	var mesh := model.find_child("Snake_Head", true, false) as MeshInstance3D
	if mesh == null:
		push_error("В модели отсутствует Snake_Head")
		return result
	if not shared_key.is_empty() and _head_material_cache.has(shared_key):
		result = _head_material_cache[shared_key]
		for surface in range(result.size()):
			mesh.set_surface_override_material(surface, result[surface])
		return result
	for surface in range(mesh.mesh.get_surface_count()):
		var head_mat := mesh.get_active_material(surface) as StandardMaterial3D
		var body_mat: StandardMaterial3D = materials[mini(surface, materials.size() - 1)]
		if head_mat == null or body_mat == null:
			continue
		var shader := ShaderMaterial.new()
		shader.shader = HEAD_BLEND
		shader.set_shader_parameter("head_color", head_mat.albedo_texture)
		shader.set_shader_parameter("head_normal", head_mat.normal_texture)
		shader.set_shader_parameter("head_rough", head_mat.roughness_texture)
		shader.set_shader_parameter("head_depth", head_mat.normal_scale)
		shader.set_shader_parameter("head_metallic", head_mat.metallic)
		shader.set_shader_parameter("body_color", body_mat.albedo_texture)
		shader.set_shader_parameter("body_normal", body_mat.normal_texture)
		shader.set_shader_parameter("body_rough", body_mat.roughness_texture)
		shader.set_shader_parameter("body_depth", body_mat.normal_scale)
		shader.set_shader_parameter("body_metallic", body_mat.metallic)
		mesh.set_surface_override_material(surface, shader)
		result.append(shader)
	if not shared_key.is_empty():
		_head_material_cache[shared_key] = result
	return result

static func apply_head(model: Node3D, skin: Dictionary) -> Array[ShaderMaterial]:
	var source: Node3D = skin.head.instantiate()
	for node in source.find_children("*", "MeshInstance3D", true, false):
		var from := node as MeshInstance3D
		var to := model.get_node_or_null(NodePath(str(from.name))) as MeshInstance3D
		if to == null:
			push_warning("Не найден узел головы: " + str(from.name))
			continue
		to.mesh = from.mesh
		for surface in range(from.mesh.get_surface_count()):
			to.set_surface_override_material(surface, from.get_active_material(surface))
	source.free()
	return shade_head(model, skin.body_materials)
