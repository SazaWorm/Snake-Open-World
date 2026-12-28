extends Node3D
## Еда появляется на земле вне деревьев и камней.

signal food_collected(kind: int)

const Terrain := preload("res://Scripts/Terrain.gd")
const FoodScene := preload("res://Scenes/Food.tscn")
const MAX_FOOD := 36
@export var head: Node3D
@export var decorations: Node3D
var _foods: Array[Node3D] = []
var _rng := RandomNumberGenerator.new()
var _spawn_timer := 0.0
var _spark_mesh := SphereMesh.new()
var _spark_material := StandardMaterial3D.new()


func _ready() -> void:
	_rng.randomize()
	_spark_mesh.radius = 0.5
	_spark_mesh.height = 1.0
	_spark_material.albedo_color = Color(1, 0.77, 0.2)
	_spark_material.emission_enabled = true
	_spark_material.emission = Color(1, 0.48, 0.08)
	_spark_material.emission_energy_multiplier = 0.7
	for i in range(4):
		_spawn(true, i % 3)
	for i in range(MAX_FOOD - _foods.size()):
		_spawn(false)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(head):
		return
	for i in range(_foods.size() - 1, -1, -1):
		var food := _foods[i]
		if food.global_position.distance_squared_to(head.global_position) < 0.85 * 0.85:
			_foods.remove_at(i)
			_burst(food.global_position)
			food_collected.emit(food.kind)
			food.queue_free()
	_spawn_timer += delta
	if _spawn_timer >= 1.5:
		_spawn_timer = 0.0
		if _foods.size() < MAX_FOOD:
			_spawn(false)


func _spawn(near_start: bool, kind: int = -1) -> bool:
	for attempt in range(40):
		var p: Vector2
		if near_start:
			p = Vector2(_rng.randf_range(-8, 8), _rng.randf_range(-8, 8))
			if p.length() < 2.0:
				continue
		else:
			p = Vector2(_rng.randf_range(-72, 72), _rng.randf_range(-72, 72))
		if is_instance_valid(decorations) and not decorations.call("is_clear", p, 0.55):
			continue
		var clear := true
		for food in _foods:
			if Vector2(food.position.x, food.position.z).distance_squared_to(p) < 2.25:
				clear = false
				break
		if not clear:
			continue
		var food := FoodScene.instantiate()
		food.setup(kind if kind >= 0 else _rng.randi_range(0, 2), _rng.randf_range(0, TAU))
		food.position = Vector3(p.x, Terrain.height_at(p.x, p.y) + 0.58, p.y)
		add_child(food)
		_foods.append(food)
		return true
	return false


func _burst(pos: Vector3) -> void:
	var burst := Node3D.new()
	add_child(burst)
	burst.global_position = pos
	var tween := burst.create_tween().set_parallel(true)
	for i in range(9):
		var spark := MeshInstance3D.new()
		spark.mesh = _spark_mesh
		spark.material_override = _spark_material
		burst.add_child(spark)
		spark.scale = Vector3.ONE * _rng.randf_range(0.09, 0.17)
		var direction := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(0.4, 1.5), _rng.randf_range(-1, 1))
		tween.tween_property(spark, "position", direction * 0.65, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(spark, "scale", Vector3.ZERO, 0.45)
	tween.chain().tween_callback(burst.queue_free)
