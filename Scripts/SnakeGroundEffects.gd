extends CPUParticles3D
## A single bounded particle pool follows the head during fast movement.
const Terrain := preload("res://Scripts/Terrain.gd")
var _material := StandardMaterial3D.new()
var _dust: CPUParticles3D
var _last_speed := 0.0

func _ready() -> void:
	top_level = true
	local_coords = false
	emitting = false
	amount = 32
	lifetime = 0.62
	randomness = 0.5
	explosiveness = 0.0
	direction = Vector3.UP
	spread = 68.0
	initial_velocity_min = 0.55
	initial_velocity_max = 2.0
	gravity = Vector3(0, -5.0, 0)
	scale_amount_min = 0.45
	scale_amount_max = 1.2
	_material.roughness = 1.0
	var chip := BoxMesh.new()
	chip.size = Vector3(0.035, 0.018, 0.055)
	chip.material = _material
	mesh = chip
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dust = CPUParticles3D.new()
	_dust.emitting = false
	_dust.local_coords = false
	_dust.amount = 18
	_dust.lifetime = 0.8
	_dust.randomness = 0.5
	_dust.direction = Vector3.UP
	_dust.spread = 72.0
	_dust.gravity = Vector3(0, -1.1, 0)
	_dust.initial_velocity_min = 0.25
	_dust.initial_velocity_max = 0.85
	_dust.scale_amount_min = 0.5
	_dust.scale_amount_max = 1.4
	var puff := SphereMesh.new()
	puff.radius = 0.055
	puff.height = 0.11
	puff.radial_segments = 8
	puff.rings = 4
	var dust_mat := StandardMaterial3D.new()
	dust_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dust_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dust_mat.albedo_color = Color(0.57, 0.43, 0.25, 0.34)
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0))
	fade.add_point(0.2, Color(1, 1, 1, 1))
	fade.set_color(fade.get_point_count() - 1, Color(1, 1, 1, 0))
	_dust.color_ramp = fade
	puff.material = dust_mat
	_dust.mesh = puff
	_dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_dust)

func update_contact(head: Node3D, speed: float, turn: float, boost: bool) -> void:
	var back := head.global_basis.z
	var p := head.global_position + back * 0.75
	p.y = Terrain.height_at(p.x, p.z) + 0.055
	global_position = p
	var weights := Terrain.surface_at(p.x, p.z)
	var intensity := clampf((speed - 3.6) / 5.0, 0.0, 1.0)
	intensity = maxf(intensity if boost else intensity * 0.30, clampf(absf(turn) * speed * 0.025, 0, 0.38))
	var braking := maxf(0.0, _last_speed - speed)
	intensity = maxf(intensity, clampf(braking * 3.0, 0.0, 0.6))
	_last_speed = speed
	_material.albedo_color = Color(0.28, 0.39, 0.12).lerp(Color(0.40, 0.26, 0.13), weights.x)
	_material.albedo_color = _material.albedo_color.lerp(Color(0.40, 0.39, 0.34), weights.y)
	initial_velocity_max = 0.7 + intensity * 1.3
	emitting = intensity > 0.08
	_dust.emitting = intensity > 0.18 and weights.x > 0.28
