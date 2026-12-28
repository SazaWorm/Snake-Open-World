extends Node3D
## Рельеф и высота поверхности используют одну формулу.

const HALF_SIZE := 210
const PLAY_LIMIT := 68.0

static func _hill(x: float, z: float, cx: float, cz: float, sx: float, sz: float, h: float) -> float:
	return h * exp(-pow((x - cx) / sx, 2.0) - pow((z - cz) / sz, 2.0))

static func _rim(x: float, z: float) -> float:
	# A rounded square follows the playable perimeter.
	return pow(pow(absf(x), 8.0) + pow(absf(z), 8.0), 0.125)


static func height_at(x: float, z: float) -> float:
	var rolling := 1.05 * sin(x * 0.068 + 0.5 * sin(z * 0.047)) * cos(z * 0.062)
	rolling += 0.48 * sin(z * 0.13 + x * 0.041) + 0.13 * cos(x * 0.26 - z * 0.19)
	rolling += _hill(x, z, -34, -25, 19, 23, 4.8)
	rolling += _hill(x, z, 31, 29, 22, 17, 4.0)
	rolling -= _hill(x, z, 4, -34, 13, 19, 2.8)
	rolling -= _hill(x, z, 38, -14, 7, 25, 2.0)
	var rim := _rim(x, z)
	var angle := atan2(z, x)
	var ridge := 111.0 + 7.0 * sin(angle * 5.0 + 0.8) + 4.0 * cos(angle * 11.0)
	var crest := exp(-pow((rim - ridge) / 20.0, 2.0))
	var peaks := 29.0 + 9.0 * sin(angle * 7.0 + 0.3) + 6.0 * cos(angle * 13.0)
	var crags := 1.0 + 0.10 * sin(x * 0.31 + z * 0.21) + 0.07 * cos(z * 0.43 - x * 0.16)
	var foothill := smoothstep(61.0, 83.0, rim)
	var folded := 1.0 - absf(sin(x * 0.105 + z * 0.079 + 1.8 * sin(z * 0.052)))
	var cuts := 1.0 - absf(sin(x * 0.27 - z * 0.19 + sin(x * 0.11)))
	var relief := (folded * 5.0 + cuts * 1.6 - 3.2) * smoothstep(73.0, 97.0, rim)
	var inner_ridge := 13.0 * exp(-pow((rim - 79.0) / 10.0, 2.0)) * smoothstep(62.0, 72.0, rim)
	var saddle := 9.0 * exp(-pow((rim - 106.0) / 19.0, 2.0)) * smoothstep(65.0, 85.0, rim)
	return rolling + (crest * peaks * crags + relief) * foothill + inner_ridge + saddle + 9.0 * exp(-pow((rim - 151.0) / 22.0, 2.0))

## Surface weights used by both the ground shader and contact effects.
static func surface_at(x: float, z: float) -> Vector3:
	return _surface_weights(x, z, normal_at(x, z))

static func _surface_weights(x: float, z: float, normal: Vector3) -> Vector3:
	var slope := 1.0 - normal.y
	var patches := 0.5 + 0.23 * sin(x * 0.135 + sin(z * 0.08) * 2.0) + 0.23 * cos(z * 0.17 - x * 0.06)
	var rock := clampf(smoothstep(0.035, 0.22, slope) + smoothstep(0.76, 0.98, patches) * 0.55, 0, 1)
	rock = maxf(rock, smoothstep(66.0, 86.0, _rim(x, z)) * 0.96)
	var dirt := (1.0 - rock) * smoothstep(0.49, 0.80, patches)
	var dry := (1.0 - rock - dirt) * (0.5 + 0.5 * sin(x * 0.055 - z * 0.083))
	return Vector3(dirt, rock, dry)

static func normal_at(x: float, z: float) -> Vector3:
	var dx := height_at(x + 0.1, z) - height_at(x - 0.1, z)
	var dz := height_at(x, z + 0.1) - height_at(x, z - 0.1)
	return Vector3(-dx / 0.2, 1.0, -dz / 0.2).normalized()


func _ready() -> void:
	var side := HALF_SIZE * 2 + 1
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var heights := PackedFloat32Array()
	for z_index in range(side):
		for x_index in range(side):
			var x := float(x_index - HALF_SIZE)
			var z := float(z_index - HALF_SIZE)
			var y := height_at(x, z)
			vertices.append(Vector3(x, y, z))
			heights.append(y)
	for z_index in range(side):
		for x_index in range(side):
			var x := float(x_index - HALF_SIZE)
			var z := float(z_index - HALF_SIZE)
			var left := maxi(0, x_index - 1)
			var right := mini(side - 1, x_index + 1)
			var back := maxi(0, z_index - 1)
			var front := mini(side - 1, z_index + 1)
			var dx := (heights[z_index * side + right] - heights[z_index * side + left]) / (right - left)
			var dz := (heights[front * side + x_index] - heights[back * side + x_index]) / (front - back)
			var normal := Vector3(-dx, 1.0, -dz).normalized()
			normals.append(normal)
			var weights := _surface_weights(x, z, normal)
			colors.append(Color(weights.x, weights.y, weights.z, 1.0))
	for z_index in range(side - 1):
		for x_index in range(side - 1):
			var a := z_index * side + x_index
			indices.append_array(PackedInt32Array([a, a + 1, a + side, a + 1, a + side + 1, a + side]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	$Surface.mesh = mesh
	var shape := HeightMapShape3D.new()
	shape.map_width = side
	shape.map_depth = side
	shape.map_data = heights
	$Collision.shape = shape
