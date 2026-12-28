extends SceneTree

var failures := 0

func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	if ok:
		print("OK: ", message)
	else:
		failures += 1
		push_error(message)


func _run() -> void:
	var scene = load("res://Scenes/EnvironmentTest.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	scene.start_game()
	await process_frame
	var decor = scene.get_node("World/Decorations")
	var body = scene.get_node("Snake/Body")
	var head = scene.get_node("Snake/Head")
	var spawner = scene.get_node("FoodSpawner")
	check(decor.placed_count > 500, "Environment placed")
	check(decor._lod_groups.size() > 0, "Tree LOD groups")
	check(decor.get_node("EnvironmentCollisions").get_child_count() > 0, "Collision shapes")
	check(not decor.is_clear(Vector2(-8, -5), .1), "Tree trunk blocks movement")
	check(decor.is_clear(Vector2(0, -16), .35), "Arch passage is clear")
	var lod_valid := true
	for group in decor._lod_groups:
		var visible_levels := int(group.near.visible) + int(group.middle.visible) + int(group.far.visible)
		lod_valid = lod_valid and visible_levels == 1
	check(lod_valid, "One tree detail level per batch")
	check(body.mesh != null, "Hybrid body")
	check(spawner._foods.size() == 36, "Pickup population")
	var clear := true
	var kinds := {}
	for food in spawner._foods:
		clear = clear and decor.is_clear(Vector2(food.position.x, food.position.z), .55)
		kinds[food.kind] = true
	check(clear and kinds.size() == 3, "Pickups clear of obstacles")
	var initial: float = body.length
	spawner._foods[0].global_position = head.global_position
	for i in range(50):
		await physics_frame
	check(scene.food_count >= 1 and body.length >= initial + .5, "Collection and growth")
	var start: Vector3 = head.position
	Input.action_press("move_forward")
	Input.action_press("turn_left")
	for i in range(35):
		await physics_frame
	Input.action_release("move_forward")
	Input.action_release("turn_left")
	check(head.position.distance_to(start) > .5, "Movement and steering")
	var target: float = body.target_length
	scene._on_mob_contact()
	check(body.target_length < target, "Mob contact reduces length")
	scene.set_game_paused(true)
	check(paused, "Pause")
	scene.set_game_paused(false)
	check(not paused, "Resume")
	print("Failures: ", failures)
	scene.free()
	await create_timer(.3).timeout
	quit(1 if failures else 0)
