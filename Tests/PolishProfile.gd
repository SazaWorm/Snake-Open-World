extends SceneTree
## Rendered, repeatable scene benchmark. Run with a window and --disable-vsync.

const GAME := "res://Scenes/EnvironmentTest.tscn"
const MOB := "res://Scenes/HostileMob.tscn"
const WARMUP := 60
const SAMPLES := 120
var results: Array[Dictionary] = []
var viewport_rid: RID

func _inventory(game: Node) -> Dictionary:
	var meshes := {}
	var materials := {}
	var textures := {}
	var lights := []
	var instances := 0
	var triangles := 0
	var nodes := game.find_children("*", "Node", true, false)
	for node in nodes:
		if node is Light3D:
			lights.append({"type": node.get_class(), "shadows": node.shadow_enabled})
		if not node is MeshInstance3D and not node is MultiMeshInstance3D:
			continue
		var mesh: Mesh
		var count := 1
		if node is MultiMeshInstance3D:
			if not node.is_visible_in_tree():
				continue
			mesh = node.multimesh.mesh
			count = node.multimesh.instance_count
		else:
			mesh = node.mesh
		if mesh == null:
			continue
		instances += count
		var id := mesh.get_instance_id()
		if not meshes.has(id):
			var n := 0
			for s in range(mesh.get_surface_count()):
				var arrays := mesh.surface_get_arrays(s)
				var idx = arrays[Mesh.ARRAY_INDEX]
				n += (idx.size() if idx != null and idx.size() > 0 else arrays[Mesh.ARRAY_VERTEX].size()) / 3
				var mat := mesh.surface_get_material(s)
				if mat != null:
					materials[mat.get_instance_id()] = true
					if mat is StandardMaterial3D:
						for tex in [mat.albedo_texture, mat.normal_texture, mat.roughness_texture, mat.ao_texture, mat.metallic_texture]:
							if tex != null:
								textures[tex.get_instance_id()] = {"path": tex.resource_path, "width": tex.get_width(), "height": tex.get_height()}
			meshes[id] = n
		triangles += int(meshes[id]) * count
	return {"nodes": nodes.size(), "visible_mesh_instances_before_frustum_culling": instances, "triangles_before_frustum_culling": triangles, "unique_meshes": meshes.size(), "standard_surface_materials": materials.size(), "standard_material_textures": textures.values(), "lights": lights}

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	Engine.max_fps = 120
	viewport_rid = root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport_rid, true)
	var game = load(GAME).instantiate()
	root.add_child(game)
	current_scene = game
	game.start_game()
	var inventory := _inventory(game)
	print("INVENTORY ", JSON.stringify(inventory))
	var decor = game.get_node("World/Decorations")
	var positions: Array[Vector2] = []
	for group in decor.get_children():
		if group is MultiMeshInstance3D and group.visible:
			for i in range(group.multimesh.instance_count):
				var p: Vector3 = group.multimesh.get_instance_transform(i).origin
				positions.append(Vector2(p.x, p.z))
	var sparse := Vector2.ZERO
	var dense := Vector2.ZERO
	var low := 100000
	var high := -1
	for x in range(-60, 61, 10):
		for z in range(-60, 61, 10):
			var point := Vector2(x, z)
			if not decor.is_clear(point, 1.5):
				continue
			var count := 0
			for p in positions:
				if p.distance_squared_to(point) < 225.0:
					count += 1
			if count < low:
				low = count
				sparse = point
			if count > high:
				high = count
				dense = point
	var snake = game.get_node("Snake")
	var body = snake.get_node("Body")
	var mobs = game.get_node("Mobs")
	var camera = game.get_node("FollowCamera")
	for scenario in ["sparse", "dense", "long", "many_mobs"]:
		var p: Vector2 = sparse if scenario == "sparse" else dense
		snake._position = p
		snake._yaw = 0.0
		snake._update_head()
		snake.head.reset_physics_interpolation()
		camera._initialized = false
		camera._process(0.0)
		body.length = 60.0 if scenario == "long" else 5.4
		body.target_length = body.length
		body.initialize(snake.head.position)
		if scenario == "many_mobs":
			for i in range(14):
				var mob = load(MOB).instantiate()
				mob.target = snake.head
				mob.decorations = decor
				mobs.add_child(mob)
				var angle := TAU * i / 14.0
				mob.place_at(p + Vector2(cos(angle), sin(angle)) * 9.0, angle)
				mob.reset_physics_interpolation()
				mobs._mobs.append(mob)
		Input.action_press("move_forward")
		var times: Array[float] = []
		var cpu := 0.0
		var gpu := 0.0
		var draws := 0.0
		var tris := 0.0
		var physics := 0.0
		var process := 0.0
		var previous := Time.get_ticks_usec()
		for frame in range(WARMUP + SAMPLES):
			await process_frame
			var now := Time.get_ticks_usec()
			if frame >= WARMUP:
				times.append((now - previous) / 1000.0)
				cpu += RenderingServer.viewport_get_measured_render_time_cpu(viewport_rid)
				gpu += RenderingServer.viewport_get_measured_render_time_gpu(viewport_rid)
				draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
				tris += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
				physics += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
				process += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
			previous = now
		Input.action_release("move_forward")
		times.sort()
		var total := 0.0
		for t in times:
			total += t
		var rebuild_start := Time.get_ticks_usec()
		for i in range(10):
			body._rebuild()
		var rebuild_ms := (Time.get_ticks_usec() - rebuild_start) / 10000.0
		var row := {"scenario": scenario, "position": str(p), "nearby_placements_at_start": low if scenario == "sparse" else high, "frames": SAMPLES, "mean_ms": total / SAMPLES, "p95_ms": times[mini(SAMPLES - 1, ceili(SAMPLES * .95) - 1)], "render_cpu_ms": cpu / SAMPLES, "render_gpu_ms": gpu / SAMPLES, "process_ms": process / SAMPLES, "physics_ms": physics / SAMPLES, "draw_calls": draws / SAMPLES, "primitives": tris / SAMPLES, "body_rebuild_ms": rebuild_ms}
		results.append(row)
		print(JSON.stringify(row))
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		var file := FileAccess.open(args[0], FileAccess.WRITE)
		file.store_string(JSON.stringify({"adapter": RenderingServer.get_video_adapter_name(), "inventory": inventory, "results": results}, "\t"))
	game.queue_free()
	await create_timer(0.5).timeout
	quit()
