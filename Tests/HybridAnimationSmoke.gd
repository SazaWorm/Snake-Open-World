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
	var snake = load("res://Scenes/SnakeHybrid.tscn").instantiate()
	root.add_child(snake)
	var visual = snake.get_node("Head/Visual")
	var body = snake.get_node("Body")
	var head = snake.get_node("Head")
	check(not visual._tongue[0].visible, "Tongue initially retracted")
	visual.advance_animation(0.92, 0.0, 0.0, 0.0)
	check(visual._tongue[0].visible and visual._tongue_amount > 0.9, "Tongue extends")
	visual.advance_animation(2.0, 0.0, 0.0, 0.0)
	check(not visual._tongue[0].visible, "Tongue retracts")
	visual.advance_animation(0.4, 4.5, 1.0, 1.2)
	check(absf(visual.rotation.x) > 0.001 and absf(visual.rotation.z) > 0.001, "Head motion and turn lean")
	var pos: Vector3 = head.position
	body.set_breath(0.0)
	body.record(pos, 0.06)
	var source_mesh: Mesh = body.mesh
	body.set_breath(1.0)
	body.record(pos, 0.06)
	check(is_equal_approx(float(body._shader_mats[0].get_shader_parameter("breath")), 1.0), "Breathing drives skin deformation")
	check(body.mesh == source_mesh, "Breathing keeps source geometry")
	check(head.position.is_equal_approx(pos) and is_equal_approx(body.length, 5.4), "Breathing preserves position and length")
	snake.free()
	print("Failures: ", failures)
	quit(1 if failures else 0)
