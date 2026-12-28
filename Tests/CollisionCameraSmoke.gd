extends Node

var failures := 0

func check(value: bool, label: String) -> void:
	print(("OK " if value else "FAIL ") + label)
	if not value:
		failures += 1

func _ready() -> void:
	run.call_deferred()

func run() -> void:
	var game = load("res://Scenes/EnvironmentTest.tscn").instantiate()
	add_child(game)
	game.start_game()
	var camera = game.get_node("FollowCamera")
	var overlay = game.get_node("CollisionOverlay")
	var snake = game.get_node("Snake")
	var decor = game.get_node("World/Decorations")
	var key := InputEventKey.new()
	key.keycode = KEY_F3
	key.pressed = true
	overlay._input(key)
	await get_tree().process_frame
	await get_tree().process_frame
	check(overlay._enabled and not overlay._views.is_empty(), "Collision overlay shows shapes")
	overlay._input(key)
	check(not overlay._enabled, "Collision overlay toggles off")
	var initial_yaw: float = snake._yaw
	Input.action_press("turn_left")
	for i in range(30):
		await get_tree().physics_frame
	Input.action_release("turn_left")
	check(absf(angle_difference(initial_yaw, snake._yaw)) > 0.1, "Turn in place")
	GameTuning.set_value("camera_min", 0.58)
	GameTuning.set_value("distance", 0.58)
	for i in range(90):
		await get_tree().process_frame
	check(camera.near <= 0.025 and camera.global_position.distance_to(camera._focus) < 1.2, "Close camera")
	GameTuning.set_value("distance", 12.0)
	for i in range(90):
		await get_tree().process_frame
	check(camera.global_position.distance_to(camera._focus) > 8.0, "Wide camera")
	check(not decor._collision_cache.is_empty(), "World shapes cached")
	check(not decor._collision_cache.has("shrub_01"), "Plants have no collider")
	for child in decor._body.get_children():
		if child is CollisionShape3D and child.shape == decor._collision_cache.get("boulder_01"):
			var point := Vector2(child.global_position.x, child.global_position.z)
			check(is_zero_approx(decor.desired_crossing_height(point)), "Large rock does not cause lift")
			break
	check(is_zero_approx(decor.desired_crossing_height(Vector2.ZERO)), "Empty ground has no lift")
	check(decor.head_overlaps(Vector2.ZERO, 0.0, 0.0).is_empty(), "Empty space is clear")
	var tree_shape: CollisionShape3D
	for child in decor._body.get_children():
		if child is CollisionShape3D and child.shape == decor._collision_cache.get("oak_01"):
			tree_shape = child
			break
	check(tree_shape != null, "Tree collider available")
	if tree_shape != null:
		var p := Vector2(tree_shape.global_position.x, tree_shape.global_position.z)
		check(not decor.head_overlaps(p, 0.0, 0.0).is_empty(), "Tree blocks head")
		check(decor.head_overlaps(p + Vector2(1.5, 0), 0.0, 0.0).is_empty(), "Space beside trunk is clear")
	for child in decor._body.get_children():
		if child is CollisionShape3D and child.shape == decor._collision_cache.get("fallen_log_01"):
			var log_point: Vector3 = child.global_transform * Vector3(1.2, 0.3, 0)
			check(not decor.head_overlaps(Vector2(log_point.x, log_point.z), 0.0, 0.0).is_empty(), "Log end blocks head")
			break
	var bodies: Array = snake._rig._bodies
	check(bodies.size() >= 3, "Multiple body sections")
	for index in [0, bodies.size() / 2, bodies.size() - 1]:
		var section: AnimatableBody3D = bodies[index]
		var query := PhysicsShapeQueryParameters3D.new()
		var probe := SphereShape3D.new()
		probe.radius = 0.025
		query.shape = probe
		query.collision_mask = 4
		query.transform = Transform3D(Basis.IDENTITY, section.global_position)
		var found := false
		for hit in snake.get_world_3d().direct_space_state.intersect_shape(query, 32):
			found = found or hit.collider == section
		check(found, "Body section query " + str(index))
	print("World shapes: ", decor._body.get_child_count(), "; snake bodies: ", bodies.size() + 1)
	var prop = decor.breakables[0]
	var point := Vector2(prop.position.x, prop.position.z)
	decor.movement_clear(point, 0.0, 0.35, 12.0)
	await get_tree().physics_frame
	check(prop.broken and prop._solid.collision_layer == 0, "Broken collider disabled")
	check(snake._rig._head.get_child(0).shape is ConvexPolygonShape3D, "Head fitted to mesh")
	game.queue_free()
	await get_tree().create_timer(0.5).timeout
	OS.delay_msec(300)
	print("Failures: ", failures)
	get_tree().quit(1 if failures else 0)
