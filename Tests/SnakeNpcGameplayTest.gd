extends Node
## Runs controlled scenarios in the real game scene, on physics ticks.

const Game := preload("res://Scripts/GameManager.gd")
const GAME_SCENE := preload("res://Scenes/EnvironmentTest.tscn")
const NPC := preload("res://Scenes/SnakeNpc.tscn")
const Contact := preload("res://Scripts/SnakeContactGeometry.gd")
var game
var arena
var player
var results: Array = []

func _ready() -> void:
	run.call_deferred()

func check(number: int, ok: bool, detail: String) -> void:
	results.append({"test": number, "passed": ok, "detail": detail})
	print("NPC_TEST ", number, " ", "PASS" if ok else "FAIL", " ", detail)

func ticks(count: int) -> void:
	for i in range(count):
		await get_tree().physics_frame

func reset() -> void:
	Input.action_release("move_forward")
	Input.action_release("boost")
	game._show_state(Game.State.PLAYING)
	for npc in arena.active.values():
		npc.die()
		npc.queue_free()
	arena.active.clear()
	arena._player_before = {}
	player.decorations = null
	player._position = Vector2(25, 25)
	player._yaw = 0.0
	player._speed = 0.0
	player._turn_rate = 0.0
	player._lift = 0.0
	player._stun_left = 0.0
	player._slow_time = 0.0
	player._update_head()
	player.get_node("Body").initialize(player.head.position)

func place_player(p: Vector2, yaw: float = 0.0) -> void:
	player._position = p
	player._yaw = yaw
	player._update_head()
	player.get_node("Body").initialize(player.head.position)
	arena._player_before = {}

func npc(id: int, p: Vector2, yaw: float, speed: float):
	var n = NPC.instantiate()
	arena.add_child(n)
	n.setup(id, p, yaw, null)
	n.speed = speed
	n._think = 100.0
	n._desired_turn = 0.0
	n._turn = 0.0
	arena.active[id] = n
	return n

func run() -> void:
	game = GAME_SCENE.instantiate()
	add_child(game)
	arena = game.get_node("SnakeArena")
	player = game.get_node("Snake")
	# Audio is outside this mechanics test and can outlive the dummy audio driver.
	for child in game.get_node("Sound").get_children():
		if child is AudioStreamPlayer:
			child.stop()
			child.stream = null
	check(0, arena.active.size() == 3, "Начальное число NPC: %d" % arena.active.size())
	var starts := {}
	for id in arena.active:
		starts[id] = arena.active[id].position_xz
	game.start_game()
	await ticks(180)
	var moved := 0
	var inside := true
	for id in arena.active:
		var n = arena.active[id]
		if n.position_xz.distance_to(starts[id]) > 1.0:
			moved += 1
		inside = inside and n._clear(n.position_xz, n.yaw)
	check(11, moved >= 2 and inside, "Три секунды движения в мире с препятствиями, переместилось: %d" % moved)
	var bench_start := Time.get_ticks_usec()
	for i in range(120):
		var frame := {1: arena._player_snapshot()}
		for id in arena.active:
			frame[id] = arena.active[id].snapshot()
		arena.resolve(frame, frame)
	var bench_us := float(Time.get_ticks_usec() - bench_start) / 120.0
	print("NPC_BENCH snapshot_and_resolve_us ", snappedf(bench_us, 0.1))
	# Only this test scene disables world obstacles, to isolate snake contacts.
	game.get_node("Mobs").process_mode = Node.PROCESS_MODE_DISABLED
	game.get_node("FoodSpawner").process_mode = Node.PROCESS_MODE_DISABLED

	reset()
	place_player(Vector2(0, 2))
	npc(2, Vector2(-4, 0), PI / 2, 0)
	Input.action_press("move_forward")
	await ticks(65)
	var ui = game.get_node("GameUI")
	check(1, game.state == Game.State.DEAD and get_tree().paused and ui._pause.visible and ui._pause_title.text == "Игра окончена", "Игрок пересёк тело NPC, показан экран проигрыша")

	reset()
	place_player(Vector2.ZERO)
	npc(2, Vector2(-2, 2), -PI / 2, 3.5)
	await ticks(55)
	check(2, not arena.active.has(2) and game.state == Game.State.PLAYING, "NPC атаковал тело игрока")

	reset()
	npc(2, Vector2(-2, 2), -PI / 2, 3.5)
	npc(3, Vector2(0, -2), 0, 0)
	await ticks(55)
	check(3, not arena.active.has(2) and arena.active.has(3), "Погиб только атакующий NPC")

	reset()
	npc(2, Vector2(0.80, 5), 0, 3.5)
	npc(3, Vector2(0, -3), 0, 0)
	await ticks(150)
	check(4, arena.active.size() == 2, "Параллельный проход с зазором")

	reset()
	npc(2, Vector2(-0.25, 0), PI / 2, 0)
	npc(3, Vector2(0.25, 0), -PI / 2, 0)
	await ticks(4)
	check(5, arena.active.size() == 2, "Контакт голов без гибели")

	reset()
	var self_n = npc(2, Vector2.ZERO, 0, 0)
	var center: Vector3 = self_n._trail[0]
	for i in range(self_n._trail.size()):
		var d := float(i) * 0.12
		self_n._trail[i] = center + Vector3(0, 0, d if d < 1.2 else maxf(0, 2.4 - d))
	self_n._update_parts()
	await ticks(4)
	var own: Dictionary = self_n.snapshot()
	var self_touch := false
	for part in own.body:
		self_touch = self_touch or Contact.swept(own.head, own.head, part, part)
	check(6, self_touch and arena.active.has(2), "Реальное пересечение головы со своим телом исключено")

	reset()
	var dead_n = npc(2, Vector2(-2, 2), -PI / 2, 3.5)
	npc(3, Vector2(0, -2), 0, 0)
	var weak: WeakRef = weakref(dead_n)
	await ticks(55)
	check(7, not arena.active.has(2) and weak.get_ref() == null and arena.active.has(3), "Погибший NPC удалён из дерева и реестра")

	reset()
	var curved = npc(3, Vector2(0, -4), 0, 3.5)
	curved._desired_turn = 1.4
	curved._turn = 1.4
	for i in range(70):
		curved.advance(1.0 / 60.0)
	curved.speed = 0.7
	curved._desired_turn = 0.5
	curved._turn = 0.5
	var target: Vector3 = curved.snapshot().body[5].pose.origin
	npc(2, Vector2(target.x + 2, target.z), PI / 2, 3.5)
	await ticks(55)
	check(8, not arena.active.has(2) and arena.active.has(3), "Атака изогнутого тела")

	reset()
	npc(2, Vector2(-4, 2), -PI / 2, 16)
	npc(3, Vector2(0, -2), 0, 0.5)
	await ticks(30)
	check(9, not arena.active.has(2) and arena.active.has(3), "Скорости 16 и 0.5")

	reset()
	npc(4, Vector2(-4, 0), PI / 2, 0)
	npc(2, Vector2(0, 0), 0, 0)
	npc(3, Vector2(2, 0), 0, 0)
	await ticks(4)
	check(10, not arena.active.has(2) and not arena.active.has(3) and arena.active.has(4), "Два атакующих в одном кадре")

	reset()
	place_player(Vector2.ZERO)
	npc(2, Vector2(-2, 2), -PI / 2, 240)
	await ticks(4)
	check(12, not arena.active.has(2) and game.state == Game.State.PLAYING, "Непрерывная проверка при перемещении на 4 единицы за кадр")

	reset()
	npc(2, Vector2(-1, 0), -PI / 2, 1)
	npc(3, Vector2(1, 0), PI / 2, 1)
	await ticks(42)
	check(13, arena.active.size() == 2, "Сближение голов до контакта")

	Input.action_release("move_forward")
	var file := FileAccess.open("res://.godot/snake_npc_integration_results.json", FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(results, "\t"))
	print("NPC_TEST COMPLETE")
	await get_tree().create_timer(0.25, true).timeout
	var failed := 0
	for result in results:
		if not result.passed:
			failed += 1
	get_tree().quit(1 if failed else 0)
