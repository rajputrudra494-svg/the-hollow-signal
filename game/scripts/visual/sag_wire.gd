class_name SagWire
extends MeshInstance3D
## A sagging overhead wire between two world points (Vesper's signature
## "wired for sound" motif). Builds a thin 4-sided tube along a parabola.

static var _material: StandardMaterial3D


static func create(parent: Node, a: Vector3, b: Vector3, sag: float = 0.6, radius: float = 0.011) -> SagWire:
	var w := SagWire.new()
	parent.add_child(w)
	w.global_transform = Transform3D.IDENTITY
	w.build(a, b, sag, radius)
	return w


func build(a: Vector3, b: Vector3, sag: float, radius: float, segments: int = 28) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts: Array[Vector3] = []
	for i in segments + 1:
		var t := float(i) / segments
		pts.append(a.lerp(b, t) + Vector3.DOWN * (4.0 * sag * t * (1.0 - t)))
	var rings: Array = []
	for i in pts.size():
		var dir := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var side := dir.cross(Vector3.UP).normalized()
		if side.length() < 0.1:
			side = Vector3.RIGHT
		var up := side.cross(dir).normalized()
		rings.append([pts[i] + up * radius, pts[i] + side * radius, pts[i] - up * radius, pts[i] - side * radius])
	for i in pts.size() - 1:
		for k in 4:
			var k2 := (k + 1) % 4
			var p0: Vector3 = rings[i][k]
			var p1: Vector3 = rings[i][k2]
			var p2: Vector3 = rings[i + 1][k2]
			var p3: Vector3 = rings[i + 1][k]
			var n := ((p0 + p2) * 0.5 - (pts[i] + pts[i + 1]) * 0.5).normalized()
			st.set_normal(n)
			for p in [p0, p1, p2, p0, p2, p3]:
				st.add_vertex(p)
	mesh = st.commit()
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.albedo_color = Color(0.035, 0.035, 0.035)
		_material.roughness = 0.45
		_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material_override = _material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED
