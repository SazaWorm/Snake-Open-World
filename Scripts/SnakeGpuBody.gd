extends "res://Scripts/SnakeHybridBody.gd"
## Keeps the trail and growth on the CPU; the vertex shader bends the skin.

const DEFORM := preload("res://Shaders/SnakeDeform.gdshader")
var _shader_mats: Array[ShaderMaterial] = []
var _frame_texture: ImageTexture
var _spare_texture: ImageTexture
var _frame_count := 2
var _settled := true
var _module_count := -1
var _source_arrays := {}
var collision_frames: Array[Transform3D] = []
var collision_revision := 0

func _ready() -> void:
	super._ready()
	process_mode = Node.PROCESS_MODE_ALWAYS
	for source in [_body_mesh, _tail_mesh]:
		var surfaces := []
		for surface in range(source.get_surface_count()):
			surfaces.append(source.surface_get_arrays(surface))
		_source_arrays[source.get_instance_id()] = surfaces
	for source in _materials:
		var original := source as StandardMaterial3D
		var mat := ShaderMaterial.new()
		mat.shader = DEFORM
		mat.set_shader_parameter("skin_color", original.albedo_texture)
		mat.set_shader_parameter("skin_normal", original.normal_texture)
		mat.set_shader_parameter("skin_roughness", original.roughness_texture)
		mat.set_shader_parameter("normal_depth", original.normal_scale)
		_shader_mats.append(mat)

func set_tint(color: Color) -> void:
	var tint := Color.WHITE.lerp(color, 0.16)
	for mat in _shader_mats:
		mat.set_shader_parameter("tint", tint)

func set_skin_materials(materials: Array) -> void:
	for i in range(mini(_shader_mats.size(), materials.size())):
		var source := materials[i] as StandardMaterial3D
		if source == null:
			continue
		var mat := _shader_mats[i]
		mat.set_shader_parameter("skin_color", source.albedo_texture)
		mat.set_shader_parameter("skin_normal", source.normal_texture)
		mat.set_shader_parameter("skin_roughness", source.roughness_texture)
		mat.set_shader_parameter("normal_depth", source.normal_scale)
		mat.set_shader_parameter("skin_metallic", source.metallic)
		mat.set_shader_parameter("tint", Color.WHITE)

func set_skin_geometry(skin: Dictionary) -> void:
	var body: Mesh = skin.body_mesh
	var tail: Mesh = skin.tail_mesh
	if body == _body_mesh and tail == _tail_mesh:
		return
	_body_mesh = body
	_tail_mesh = tail
	_source_arrays.clear()
	for source in [_body_mesh, _tail_mesh]:
		var surfaces := []
		for surface in range(source.get_surface_count()):
			surfaces.append(source.surface_get_arrays(surface))
		_source_arrays[source.get_instance_id()] = surfaces
	_module_count = -1
	if not _trail.is_empty():
		_rebuild()

func set_cross_section_scale(value: Vector2) -> void:
	for mat in _shader_mats:
		mat.set_shader_parameter("cross_section_scale", value)

func set_breath(value: float) -> void:
	super.set_breath(value)
	for mat in _shader_mats:
		mat.set_shader_parameter("breath", _breath)

func record(head_position: Vector3, delta: float) -> void:
	if _head.is_equal_approx(head_position) and is_equal_approx(length, target_length):
		if not _settled:
			for mat in _shader_mats:
				mat.set_shader_parameter("previous_frames", _frame_texture)
				mat.set_shader_parameter("previous_count", _frame_count)
			_settled = true
		return
	_settled = false
	super.record(head_position, delta)

func initialize(head_position: Vector3) -> void:
	_frame_texture = null
	_spare_texture = null
	_settled = true
	super.initialize(head_position)

func _process(_delta: float) -> void:
	var alpha := Engine.get_physics_interpolation_fraction()
	var visual := get_node_or_null("../Head/Visual") as Node3D
	var neck := global_transform.affine_inverse() * visual.get_global_transform_interpolated() if visual != null else Transform3D.IDENTITY
	for mat in _shader_mats:
		mat.set_shader_parameter("physics_alpha", alpha)
		mat.set_shader_parameter("neck_origin", neck.origin)
		mat.set_shader_parameter("neck_right", neck.basis.x.normalized())
		mat.set_shader_parameter("neck_up", neck.basis.y.normalized())
		mat.set_shader_parameter("neck_forward", neck.basis.z.normalized())

func _rebuild() -> void:
	if _body_mesh == null or _tail_mesh == null or _shader_mats.is_empty():
		return
	var body_length := maxf(0.0, length - TAIL_LENGTH)
	var modules := maxi(1, ceili(body_length / MODULE_LENGTH))
	if modules != _module_count:
		_build_source_mesh(modules)
		_module_count = modules
	var frames := _frames()
	collision_frames = frames
	collision_revision += 1
	var width := mini(1024, maxi(2, ceili(float(frames.size()) / 16.0) * 16))
	var height := ceili(float(frames.size()) / width) * 3
	var values := PackedFloat32Array()
	values.resize(width * height * 4)
	var bounds := AABB(frames[0].origin, Vector3.ZERO)
	for i in range(frames.size()):
		var frame := frames[i]
		bounds = bounds.expand(frame.origin)
		var base := ((i / width) * 3 * width + i % width) * 4
		for row in range(3):
			var v: Vector3 = frame.origin if row == 0 else (frame.basis.x if row == 1 else frame.basis.y)
			var at := base + row * width * 4
			values[at] = v.x
			values[at + 1] = v.y
			values[at + 2] = v.z
			values[at + 3] = 1.0
	var image := Image.create_from_data(width, height, false, Image.FORMAT_RGBAF, values.to_byte_array())
	var old_texture := _frame_texture
	var old_count := _frame_count
	if _spare_texture == null or _spare_texture.get_width() != width or _spare_texture.get_height() != height:
		_spare_texture = ImageTexture.create_from_image(image)
	else:
		_spare_texture.update(image)
	_frame_texture = _spare_texture
	_spare_texture = old_texture
	_frame_count = frames.size()
	for mat in _shader_mats:
		mat.set_shader_parameter("frames", _frame_texture)
		mat.set_shader_parameter("previous_frames", old_texture if old_texture != null else _frame_texture)
		mat.set_shader_parameter("previous_count", old_count if old_texture != null else _frame_count)
	custom_aabb = bounds.grow(0.8)
	var last_start := (modules - 1) * MODULE_LENGTH
	for mat in _shader_mats:
		mat.set_shader_parameter("frame_count", frames.size())
		mat.set_shader_parameter("total_length", length)
		mat.set_shader_parameter("body_length", body_length)
		mat.set_shader_parameter("last_start", last_start)
		mat.set_shader_parameter("last_scale", (body_length - last_start) / MODULE_LENGTH)

func _build_source_mesh(modules: int) -> void:
	var result := ArrayMesh.new()
	for surface in range(_body_mesh.get_surface_count()):
		var vertices := PackedVector3Array()
		var normals := PackedVector3Array()
		var tangents := PackedFloat32Array()
		var uvs := PackedVector2Array()
		var uv2 := PackedVector2Array()
		var indices := PackedInt32Array()
		for module in range(modules):
			_append_source(_body_mesh, surface, module * MODULE_LENGTH, false, vertices, normals, tangents, uvs, uv2, indices)
		_append_source(_tail_mesh, surface, 0.0, true, vertices, normals, tangents, uvs, uv2, indices)
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_TANGENT] = tangents
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_TEX_UV2] = uv2
		arrays[Mesh.ARRAY_INDEX] = indices
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		result.surface_set_material(surface, _shader_mats[surface])
	mesh = result

func _append_source(source: Mesh, surface: int, start: float, tail: bool, vertices: PackedVector3Array, normals: PackedVector3Array, tangents: PackedFloat32Array, uvs: PackedVector2Array, uv2: PackedVector2Array, indices: PackedInt32Array) -> void:
	var arrays: Array = _source_arrays[source.get_instance_id()][surface]
	var src_v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var src_n: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var src_uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var src_t: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT] if arrays[Mesh.ARRAY_TANGENT] != null else PackedFloat32Array()
	var offset := vertices.size()
	for i in range(src_v.size()):
		var v := src_v[i]
		vertices.append(Vector3(v.x, v.y, start + v.z))
		normals.append(src_n[i])
		uvs.append(src_uv[i])
		uv2.append(Vector2(1.0 if tail else 0.0, 0.0))
		if src_t.size() == src_v.size() * 4:
			tangents.append(src_t[i * 4])
			tangents.append(src_t[i * 4 + 1])
			tangents.append(src_t[i * 4 + 2])
			tangents.append(src_t[i * 4 + 3])
		else:
			var tangent := Vector3(-v.y, v.x, 0).normalized()
			tangents.append(tangent.x)
			tangents.append(tangent.y)
			tangents.append(tangent.z)
			tangents.append(1.0)
	for index in arrays[Mesh.ARRAY_INDEX]:
		indices.append(offset + index)
