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
	var snake = game.get_node("Snake")
	var decor = game.get_node("World/Decorations")
	var body = snake.get_node("Body")
	var initial: Vector3 = snake.head.position
	Input.action_press("move_forward")
	for i in range(60):
		await get_tree().physics_frame
	check(snake.head.position.distance_to(initial) > 0.5, "Flat movement")
	Input.action_press("turn_left")
	for i in range(45):
		await get_tree().physics_frame
	Input.action_release("turn_left")
	Input.action_release("move_forward")
	check(absf(snake._yaw) > 0.1, "Turning")
	var old_length: float = body.length
	body.grow(1.0)
	for i in range(60):
		await get_tree().physics_frame
	check(body.length > old_length + 0.5, "Growth")
	check(snake._rig._bodies.size() > 0, "Body collision capsules")
	check(not decor._crossables.is_empty(), "Traversable scenery registered")
	var rock_shape: CollisionShape3D = decor._surfaces.get_child(0)
	var rock := Vector4(rock_shape.global_position.x, rock_shape.global_position.z, 0.0, 0.0)
	rock.w = decor.desired_crossing_height(Vector2(rock.x, rock.y))
	var rock_point := Vector2(rock.x, rock.y)
	check(rock.w > 0.0, "Rock crossing height")
	check(not decor.movement_clear(rock_point, 0.0, 0.35, 0.0), "Rock blocks at ground level")
	check(decor.movement_clear(rock_point, rock.w, 0.35, 0.0), "Rock clears at height")
	snake._position = rock_point - Vector2(3.0, 0.0)
	snake._yaw = -PI / 2.0
	snake._lift = 0.0
	snake._speed = 4.5
	snake._update_head()
	body.initialize(snake.head.position)
	var peak := 0.0
	Input.action_press("move_forward")
	for i in range(100):
		await get_tree().physics_frame
		peak = maxf(peak, snake._lift)
	Input.action_release("move_forward")
	print("Rock crossing: peak=", peak, " required=", rock.w, " position=", snake._position, " target=", rock_point)
	check(peak >= rock.w - 0.06 and snake._position.x > rock_point.x, "Snake crawls across rock")
	# Build a trail crossing the upcoming path, then drive through it.
	snake._position = Vector2.ZERO
	snake._yaw = 0.0
	snake._lift = 0.0
	snake._speed = 4.5
	snake._update_head()
	body.initialize(snake.head.position)
	body._trail.clear()
	var corners := [Vector2.ZERO, Vector2(0, 3), Vector2(3, 3), Vector2(3, -1.5), Vector2(-3, -1.5)]
	for segment in range(corners.size() - 1):
		var a: Vector2 = corners[segment]
		var b: Vector2 = corners[segment + 1]
		var samples := ceili(a.distance_to(b) / 0.14)
		for j in range(1, samples + 1):
			var p := a.lerp(b, float(j) / samples)
			body._trail.append(Vector3(p.x, preload("res://Scripts/Terrain.gd").height_at(p.x, p.y) + 0.28, p.y))
	body.length = 16.0
	body.target_length = 16.0
	peak = 0.0
	Input.action_press("move_forward")
	for i in range(45):
		await get_tree().physics_frame
		peak = maxf(peak, snake._lift)
	Input.action_release("move_forward")
	check(peak > 0.4 and snake._position.y < -2.0, "Snake crawls across its own trail")
	var saved_trail: Array = body._trail.duplicate()
	var test_point := Vector2(snake.head.position.x + 4.0, snake.head.position.z)
	var base := preload("res://Scripts/Terrain.gd").height_at(test_point.x, test_point.y) + 0.28
	body._trail[19] = Vector3(test_point.x, base, test_point.y)
	check(snake._self_height(test_point) > 0.5, "Self crossing requests lift")
	body._trail = saved_trail
	var phantom_point := Vector2(50, 50)
	body._trail.append(Vector3(50, base + 2.0, 50))
	check(is_zero_approx(snake._self_height(phantom_point)), "Unused trail cannot cause lift")
	body._trail.pop_back()
	var prop = decor.breakables[0]
	var p := Vector2(prop.position.x, prop.position.z)
	check(not decor.movement_clear(p, 0.0, 0.35, 0.0), "Low speed blocks")
	check(not prop.broken, "Low speed preserves prop")
	check(decor.movement_clear(p, 0.0, 0.35, 10.0), "High speed breaks prop")
	check(prop.broken and snake._stun_left > 0.0, "Impact triggers stun")
	await get_tree().physics_frame
	await get_tree().physics_frame
	check(snake._stars.visible, "Stun stars appear")
	for i in range(150):
		await get_tree().physics_frame
	check(snake._stun_left <= 0.0 and not snake._stars.visible, "Stun expires")
	Input.action_press("move_forward")
	for i in range(20):
		await get_tree().physics_frame
	Input.action_release("move_forward")
	check(snake._speed > 0.0, "Control restored")
	game.change_setting("music", 0.2)
	game.change_setting("effects", 0.4)
	var sound = game.get_node("Sound")
	check(is_equal_approx(sound._music.volume_db, linear_to_db(0.2)) and is_equal_approx(sound._effects.coin.volume_db, linear_to_db(0.4)), "Independent audio levels")
	var hiss_seen := false
	for i in range(300):
		await get_tree().physics_frame
		hiss_seen = hiss_seen or snake._hiss_cooldown > 0.0
	check(hiss_seen, "Tongue triggers hiss")
	var started := Time.get_ticks_usec()
	var broken_count := 0
	for item in decor.breakables:
		if broken_count >= 8:
			break
		var point := Vector2(item.position.x, item.position.z)
		if decor.movement_clear(point, 0.0, 0.35, 12.0) and item.broken:
			broken_count += 1
	print("Burst creation ms: ", (Time.get_ticks_usec() - started) / 1000.0)
	check(broken_count == 8, "Eight consecutive breaks")
	for i in range(180):
		await get_tree().physics_frame
	check(snake._stun_left <= 0.0, "Burst stun expires")
	var ram_prop = null
	for item in decor.breakables:
		if not item.broken and item.material_type == 0:
			ram_prop = item
			break
	check(ram_prop != null, "Wood prop available")
	if ram_prop != null:
		snake._position = Vector2(ram_prop.position.x, ram_prop.position.z) + Vector2(0, 2.2)
		snake._yaw = 0.0
		snake._lift = 0.0
		snake._speed = 8.0
		snake._update_head()
		body.initialize(snake.head.position)
		Input.action_press("move_forward")
		Input.action_press("boost")
		for i in range(35):
			await get_tree().physics_frame
		Input.action_release("boost")
		Input.action_release("move_forward")
		check(ram_prop.broken, "Moving snake rams wooden prop")
	game.queue_free()
	await get_tree().create_timer(0.5).timeout
	OS.delay_msec(300)
	print("Failures: ", failures)
	get_tree().quit(1 if failures else 0)
