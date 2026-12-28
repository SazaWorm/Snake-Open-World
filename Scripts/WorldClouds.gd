extends Node3D
## Soft, low resolution cloud volumes, batched in one draw.
const CLOUD := preload("res://Shaders/CloudVolume.gdshader")
var _drift := 0.0
var _batch: MultiMeshInstance3D

func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4269
	var transforms: Array[Transform3D] = []
	for cluster in range(13):
		var angle := TAU * cluster / 13.0 + rng.randf_range(-0.14, 0.14)
		var centre := Vector3(cos(angle), 0, sin(angle)) * rng.randf_range(85, 185)
		centre.y = rng.randf_range(49, 75)
		var width := rng.randf_range(8, 20)
		for i in range(rng.randi_range(6, 11)):
			var pos := centre + Vector3(rng.randf_range(-width, width), rng.randf_range(-1.5, 2.0), rng.randf_range(-5, 5))
			var size := Vector3(rng.randf_range(5, 11), rng.randf_range(1.4, 3.6), rng.randf_range(3, 8))
			transforms.append(Transform3D(Basis.IDENTITY.scaled(size), pos))
	var sphere := SphereMesh.new()
	sphere.radial_segments = 16
	sphere.rings = 8
	sphere.radius = 1.0
	sphere.height = 2.0
	var material := ShaderMaterial.new()
	material.shader = CLOUD
	sphere.material = material
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = sphere
	multi.instance_count = transforms.size()
	for i in range(transforms.size()):
		multi.set_instance_transform(i, transforms[i])
	_batch = MultiMeshInstance3D.new()
	_batch.multimesh = multi
	_batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_batch)

func _process(delta: float) -> void:
	_drift = fmod(_drift + delta * 0.32, TAU)
	_batch.position.x = sin(_drift) * 12.0
