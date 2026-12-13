@tool
extends EditorScenePostImport
## Post-import step for Blender exports (.glb). Replaces the placeholder
## materials exported from Blender with Vesper's Godot master materials, by
## name: a Blender material "M_brick" becomes res://materials/vs0/M_brick.tres.
## Unknown names are left as they are and reported, so typos are caught.
##
## Set as the import script of each .glb (Import dock → Import Script), along
## with Meshes → Light Baking: Static Lightmaps so UV2 is generated.

const MATERIAL_DIRS: PackedStringArray = ["res://materials/vs0/"]


func _post_import(scene: Node) -> Object:
	var missing := {}
	_walk(scene, missing)
	if not missing.is_empty():
		push_warning("vesper_import: no master material for %s in %s" % [", ".join(missing.keys()), get_source_file()])
	return scene


func _walk(node: Node, missing: Dictionary) -> void:
	if node is MeshInstance3D and node.mesh:
		var mesh: Mesh = node.mesh
		for i in mesh.get_surface_count():
			var mat := mesh.surface_get_material(i)
			if mat == null:
				continue
			var found := _find(mat.resource_name)
			if found:
				mesh.surface_set_material(i, found)
			else:
				missing[mat.resource_name] = true
	for c in node.get_children():
		_walk(c, missing)


func _find(mat_name: String) -> Material:
	for dir in MATERIAL_DIRS:
		var path := dir + mat_name + ".tres"
		if ResourceLoader.exists(path):
			return load(path)
	return null
