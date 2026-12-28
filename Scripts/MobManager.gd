extends Node3D

signal player_contact

const MobScene := preload("res://Scenes/HostileMob.tscn")
@export var head: Node3D
@export var decorations: Node3D
var nearby := false
var _mobs: Array[Node3D] = []


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 50381
	for i in range(6):
		for attempt in range(80):
			var p := Vector2(rng.randf_range(-65, 65), rng.randf_range(-65, 65))
			if p.length() < 16.0 or (is_instance_valid(decorations) and not decorations.call("is_clear", p, 0.9)):
				continue
			var mob := MobScene.instantiate()
			mob.target = head
			mob.decorations = decorations
			add_child(mob)
			mob.place_at(p, rng.randf_range(0, TAU))
			mob.reset_physics_interpolation()
			_mobs.append(mob)
			break


func _physics_process(delta: float) -> void:
	nearby = false
	for mob in _mobs:
		if mob.advance(delta):
			player_contact.emit()
		nearby = nearby or mob.alert
