extends Node

const Terrain := preload("res://Scripts/Terrain.gd")
var failures := 0

func check(ok: bool, label: String) -> void:
	print(("OK " if ok else "FAIL ") + label)
	if not ok:
		failures += 1

func _ready() -> void:
	run.call_deferred()

func run() -> void:
	var started := Time.get_ticks_msec()
	var game = load("res://Scenes/EnvironmentTest.tscn").instantiate()
	add_child(game)
	game.start_game()
	await get_tree().physics_frame
	print("World load ms: ", Time.get_ticks_msec() - started)
	var snake = game.get_node("Snake")
	var decor = game.get_node("World/Decorations")
	var terrain = game.get_node("World/Terrain")
	var state: PhysicsDirectSpaceState3D = terrain.get_world_3d().direct_space_state
	var max_error := 0.0
	for x in range(-65, 66, 5):
		for z in range(-65, 66, 5):
			var ray := PhysicsRayQueryParameters3D.create(Vector3(x, 80, z), Vector3(x, -30, z), 1)
			var hit := state.intersect_ray(ray)
			if hit.is_empty():
				failures += 1
			else:
				max_error = maxf(max_error, absf(float(hit.position.y) - Terrain.height_at(x, z)))
	check(max_error < 0.12, "Terrain matches physics")
	var ridge_ok := true
	for i in range(72):
		var direction := Vector2.from_angle(TAU * i / 72.0)
		var p := direction * (105.0 / Terrain._rim(direction.x, direction.y))
		ridge_ok = ridge_ok and Terrain.height_at(p.x, p.y) > 12.0
	check(ridge_ok, "Mountain ring has no low gaps")
	snake._position = Vector2(67.5, 0)
	snake._yaw = -PI / 2.0
	snake._speed = 8.0
	snake._update_head()
	snake.get_node("Body").initialize(snake.head.position)
	Input.action_press("move_forward")
	Input.action_press("boost")
	for i in range(90):
		await get_tree().physics_frame
	Input.action_release("boost")
	Input.action_release("move_forward")
	check(Terrain._rim(snake._position.x, snake._position.y) <= Terrain.PLAY_LIMIT + 0.01, "Boundary holds")
	check(not decor._collision_cache.has("shrub_01"), "Plants remain passable")
	snake._ground_effects.update_contact(snake.head, 8.0, 0.0, true)
	check(snake._ground_effects.emitting, "Sprint particles activate")
	snake._ground_effects.update_contact(snake.head, 0.0, 0.0, false)
	snake._ground_effects.update_contact(snake.head, 0.0, 0.0, false)
	check(not snake._ground_effects.emitting, "Particles stop")
	game.queue_free()
	await get_tree().create_timer(0.5).timeout
	OS.delay_msec(300)
	print("Failures: ", failures)
	get_tree().quit(1 if failures else 0)
