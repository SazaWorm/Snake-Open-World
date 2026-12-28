extends Node3D
## F3 shows the actual physics shapes near the camera.

var _enabled := false
var _views := {}
var _mesh_cache := {}
var _elapsed := 1.0
var _world_mat := StandardMaterial3D.new()
var _snake_mat := StandardMaterial3D.new()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for mat in [_world_mat, _snake_mat]:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_world_mat.albedo_color = Color(0.1, 0.85, 1.0, 0.26)
	_snake_mat.albedo_color = Color(1.0, 0.65, 0.08, 0.36)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F3:
		_enabled = not _enabled
		visible = _enabled
		_elapsed = 1.0
		get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if not _enabled:
		visible = false
		return
	visible = true
	_elapsed += delta
	if _elapsed >= 0.5:
		_elapsed = 0.0
		_refresh()
	for id in _views.keys():
		var pair: Array = _views[id]
		if not is_instance_valid(pair[0]):
			pair[1].queue_free()
			_views.erase(id)
			continue
		var shape: CollisionShape3D = pair[0]
		pair[1].global_transform = shape.global_transform
		pair[1].visible = not shape.disabled and (shape.get_parent() as CollisionObject3D).collision_layer != 0

func _refresh() -> void:
	var camera := get_viewport().get_camera_3d()
	var center := camera.global_position if camera != null else Vector3.ZERO
	var seen := {}
	for node in get_tree().current_scene.find_children("*", "CollisionShape3D", true, false):
		var shape := node as CollisionShape3D
		var owner_body := shape.get_parent() as CollisionObject3D
		if owner_body == null or shape.shape == null or (owner_body.collision_layer & 28) == 0:
			continue
		if shape.global_position.distance_squared_to(center) > 1600.0:
			continue
		var id := shape.get_instance_id()
		seen[id] = true
		if _views.has(id):
			continue
		var resource_id := shape.shape.get_instance_id()
		if not _mesh_cache.has(resource_id):
			_mesh_cache[resource_id] = shape.shape.get_debug_mesh()
		var view := MeshInstance3D.new()
		view.mesh = _mesh_cache[resource_id]
		view.material_override = _snake_mat if (owner_body.collision_layer & 4) != 0 else _world_mat
		view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(view)
		_views[id] = [shape, view]
	for id in _views.keys():
		if not seen.has(id):
			_views[id][1].queue_free()
			_views.erase(id)
