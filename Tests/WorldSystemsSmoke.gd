extends SceneTree
## Проверка еды, окружения и звуков в работающей сцене.

var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, description: String) -> void:
	if condition:
		print("OK: ", description)
	else:
		failures += 1
		push_error(description)


func _run() -> void:
	var scene: Node = load("res://Scenes/EnvironmentTest.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	scene.start_game()
	await process_frame
	var spawner = scene.get_node("FoodSpawner")
	var decor = scene.get_node("World/Decorations")
	var body = scene.get_node("Snake/Body")
	var head = scene.get_node("Snake/Head")
	var sound = scene.get_node("Sound")
	_check(decor.get_child_count() > 0, "Decorations generated")
	_check(spawner._foods.size() == 36, "Initial food population")
	var clear := true
	var kinds := {}
	for food in spawner._foods:
		clear = clear and decor.is_clear(Vector2(food.position.x, food.position.z), 0.55)
		kinds[food.kind] = true
	_check(clear, "Food outside obstacles")
	_check(kinds.size() == 3, "Coins, banknotes and coin stacks")
	_check(sound._ambient.stream != null, "Ambience available")
	_check(sound._music.stream == sound.background_music, "Music uses configured stream")
	_check(sound._effects.has("coin") and sound._effects.has("cash"), "Money collection sounds")
	_check(head.get_node_or_null("Accessories") == null, "Head accessories removed")
	var first = spawner._foods[0]
	var visual = first._visual
	var old_rotation: float = visual.rotation.y
	for i in range(10):
		await process_frame
	_check(not is_equal_approx(old_rotation, visual.rotation.y), "Food animation")
	var initial_length: float = body.length
	first.global_position = head.global_position
	for i in range(50):
		await physics_frame
	_check(scene.food_count >= 1, "Food collected and counted")
	_check(body.length >= initial_length + 0.5, "Collection grows snake")
	_check(spawner._foods.size() < 36, "Collected food removed")
	for i in range(100):
		await physics_frame
	_check(spawner._foods.size() == 36, "Food respawns")
	print("Failures: ", failures)
	scene.free()
	# Даём аудиопотоку завершить воспроизведение перед выходом теста.
	OS.delay_msec(150)
	quit(1 if failures > 0 else 0)
