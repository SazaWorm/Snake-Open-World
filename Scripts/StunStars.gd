extends Node3D
## Small orbiting stars, visible only during a stun.

var _stars: Array[MeshInstance3D] = []
var _phase := 0.0

func _ready() -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(10):
		var a := PI / 2.0 + TAU * i / 10.0
		var b := PI / 2.0 + TAU * (i + 1) / 10.0
		var ra := 0.16 if i % 2 == 0 else 0.071
		var rb := 0.071 if i % 2 == 0 else 0.16
		var edge_a := Vector3(cos(a) * ra, sin(a) * ra, 0)
		var edge_b := Vector3(cos(b) * rb, sin(b) * rb, 0)
		var inner_a := edge_a * 0.84 + Vector3.BACK * 0.018
		var inner_b := edge_b * 0.84 + Vector3.BACK * 0.018
		surface.set_color(Color(1.0, 0.89, 0.38))
		surface.add_vertex(Vector3.BACK * 0.05)
		surface.add_vertex(inner_a)
		surface.add_vertex(inner_b)
		surface.set_color(Color(0.91, 0.46, 0.06))
		for vertex in [edge_a, edge_b, inner_a, inner_a, edge_b, inner_b]:
			surface.add_vertex(vertex)
	var mesh := surface.commit()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for i in range(3):
		var star := MeshInstance3D.new()
		star.mesh = mesh
		star.material_override = material.duplicate()
		add_child(star)
		_stars.append(star)
	visible = false

func update_stars(delta: float, remaining: float, duration: float) -> void:
	visible = remaining > 0.0
	if not visible:
		return
	_phase += delta * 5.0
	var alpha := smoothstep(0.0, minf(0.3, duration), remaining)
	for i in range(_stars.size()):
		var angle := _phase + TAU * i / _stars.size()
		var star := _stars[i]
		star.position = Vector3(cos(angle) * 0.48, 0.68 + sin(angle) * 0.10, sin(angle) * 0.48)
		var camera := get_viewport().get_camera_3d()
		var size := 0.85 + 0.15 * cos(angle * 2.0)
		if camera != null:
			star.global_basis = camera.global_basis.orthonormalized().scaled_local(Vector3.ONE * size)
		else:
			star.scale = Vector3.ONE * size
		(star.material_override as StandardMaterial3D).albedo_color = Color(1.0, 1.0, 1.0, alpha)
