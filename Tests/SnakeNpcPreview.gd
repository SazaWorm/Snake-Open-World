extends Node3D
## Captures the geometric prototype in the real world using a separate test camera.

func _open_patch(decor) -> Vector2:
	var best := Vector2.ZERO
	var best_score := 1000
	for x in range(-40, 41, 10):
		for z in range(-40, 41, 10):
			var score := 0
			for dx in range(-8, 9, 2):
				for dz in range(-8, 9, 2):
					if not decor.head_overlaps(Vector2(x + dx, z + dz), 0.0, 0.0).is_empty():
						score += 1
			if score < best_score:
				best_score = score
				best = Vector2(x, z)
	return best

func _ready() -> void:
	var game = preload("res://Scenes/EnvironmentTest.tscn").instantiate()
	add_child(game)
	var arena = game.get_node("SnakeArena")
	game.get_node("Snake").hide()
	game.get_node("GameUI").visible = false
	game.get_node("TemporaryTuningPanel").visible = false
	game.get_node("FollowCamera").current = false
	var origin := _open_patch(game.get_node("World/Decorations"))
	var terrain := preload("res://Scripts/Terrain.gd")
	var index := 0
	for n in arena.active.values():
		n._decor = null
		n.position_xz = origin + [Vector2(-4, -1), Vector2(0, 4), Vector2(5, 0)][index]
		n.yaw = [0.2, -0.6, 0.8][index]
		n._trail.clear()
		var center: Vector3 = n._center(n.position_xz)
		var back := Vector3(sin(n.yaw), 0, cos(n.yaw))
		for i in range(90):
			var p := center + back * float(i) * 0.12
			p.y = terrain.height_at(p.x, p.z) + 0.25
			n._trail.append(p)
		n._desired_turn = 0.8
		n._turn = 0.8
		n._think = 100.0
		for i in range(75):
			n.advance(1.0 / 60.0)
		index += 1
	var camera := Camera3D.new()
	add_child(camera)
	var center := Vector3(origin.x, terrain.height_at(origin.x, origin.y), origin.y)
	camera.position = center + Vector3(8, 8, 11)
	camera.fov = 48
	camera.look_at(center + Vector3(0, 0, 1))
	camera.current = true
	for i in range(12):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var error := image.save_png("res://Tests/SnakeNpcPreview.png")
	print("NPC_PREVIEW ", error_string(error))
	get_tree().quit()
