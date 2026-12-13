class_name Greybox
extends RefCounted
## Greybox helpers for prototype geometry. Everything built with these is
## TEMPORARY: it is replaced by modular Blender assets in the vertical slice.

static var _mats: Dictionary = {}


static func mat(color: Color, roughness: float = 0.9, metallic: float = 0.0) -> StandardMaterial3D:
	var key := "%s|%.2f|%.2f" % [color.to_html(), roughness, metallic]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = roughness
		m.metallic = metallic
		_mats[key] = m
	return _mats[key]


static func emissive(color: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	return m


## Solid box with collision on the "world" layer.
static func box(parent: Node, size: Vector3, center: Vector3, material: Material, collide := true, node_name := "") -> Node3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = material
	if not collide:
		mi.position = center
		if node_name != "":
			mi.name = node_name
		parent.add_child(mi)
		return mi
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = center
	if node_name != "":
		body.name = node_name
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	body.add_child(mi)
	body.add_child(cs)
	parent.add_child(body)
	return body


static func cylinder(parent: Node, radius: float, height: float, center: Vector3, material: Material, collide := true) -> Node3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = 10
	mi.mesh = cm
	mi.material_override = material
	if not collide:
		mi.position = center
		parent.add_child(mi)
		return mi
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.position = center
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	cs.shape = shape
	body.add_child(mi)
	body.add_child(cs)
	parent.add_child(body)
	return body


## Wall along X or Z with optional rectangular openings (doors/windows).
## openings: Array of [offset_along, width, bottom, top]
static func wall(parent: Node, start: Vector3, length: float, height: float, thickness: float, along_x: bool, material: Material, openings: Array = []) -> void:
	var cuts := openings.duplicate()
	cuts.sort_custom(func(a, b): return a[0] < b[0])
	var cursor := 0.0
	var axis := Vector3.RIGHT if along_x else Vector3.BACK
	var depth_axis := Vector3.BACK if along_x else Vector3.RIGHT
	var seg := func(from: float, to: float, y0: float, y1: float) -> void:
		if to - from < 0.01 or y1 - y0 < 0.01:
			return
		var size := axis * (to - from) + Vector3.UP * (y1 - y0) + depth_axis * thickness
		var center := start + axis * ((from + to) * 0.5) + Vector3.UP * ((y0 + y1) * 0.5)
		box(parent, size.abs(), center, material)
	for c in cuts:
		seg.call(cursor, c[0], 0.0, height)
		seg.call(c[0], c[0] + c[1], 0.0, c[2])
		seg.call(c[0], c[0] + c[1], c[3], height)
		cursor = c[0] + c[1]
	seg.call(cursor, length, 0.0, height)
