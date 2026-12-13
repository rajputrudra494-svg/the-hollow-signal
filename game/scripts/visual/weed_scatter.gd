class_name WeedScatter
extends MultiMeshInstance3D
## Scatters crossed alpha-card weeds along line segments (kerb joints, wall
## bases, cracks). One MultiMesh draw call; deterministic for a given seed.
## Density scales with the quality preset (visual plan 1.6).

const ATLAS := preload("res://assets/textures/vs0/weeds_atlas.png")
const DENSITY := [0.5, 0.75, 1.0]

## Pairs of points: [a0, b0, a1, b1, ...] in this node's parent space.
@export var segments: PackedVector3Array
@export var per_metre: float = 3.0
@export var spread: float = 0.12
@export var size_range: Vector2 = Vector2(0.35, 0.8)
@export var random_seed: int = 7
@export var tint: Color = Color(0.85, 0.85, 0.8)

var _q := -1


func _ready() -> void:
	add_to_group(&"quality_listeners")
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	apply_quality(Settings.effective_quality())


func apply_quality(q: int) -> void:
	if q == _q:
		return
	_q = q
	_build(DENSITY[clampi(q, 0, 2)])


func _build(density: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = random_seed
	var xforms: Array[Transform3D] = []
	var customs: Array[Color] = []
	for i in range(0, segments.size() - 1, 2):
		var a := segments[i]
		var b := segments[i + 1]
		var length := a.distance_to(b)
		var dir := (b - a).normalized()
		var side := dir.cross(Vector3.UP).normalized()
		var n := int(length * per_metre * density)
		for k in n:
			# clumps: cluster weeds instead of spacing them evenly
			var t := rng.randf()
			if rng.randf() < 0.35:
				continue
			var p := a.lerp(b, t) + side * rng.randf_range(-spread, spread)
			var s := rng.randf_range(size_range.x, size_range.y)
			var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.8, 1.25), s))
			xforms.append(Transform3D(basis, p))
			customs.append(Color(float(rng.randi_range(0, 3)) / 4.0, rng.randf(), 0, 0))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _card_mesh()
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
		mm.set_instance_custom_data(i, customs[i])
	multimesh = mm


func _card_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h := 0.7
	var w := 0.35
	for ang in [0.0, PI / 2.0]:
		var d := Vector3(cos(ang), 0, sin(ang)) * w
		var n := Vector3(-sin(ang), 0.6, cos(ang)).normalized()
		var quad := [[-d, Vector2(0, 1)], [d, Vector2(1, 1)], [d + Vector3.UP * h, Vector2(1, 0)], [-d + Vector3.UP * h, Vector2(0, 0)]]
		for idx in [0, 1, 2, 0, 2, 3]:
			st.set_normal(n)
			st.set_uv(quad[idx][1])
			st.add_vertex(quad[idx][0])
	var m := st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/vesper_foliage.gdshader")
	mat.set_shader_parameter(&"atlas", ATLAS)
	mat.set_shader_parameter(&"color_tint", tint)
	mat.set_shader_parameter(&"card_height", h)
	m.surface_set_material(0, mat)
	return m
