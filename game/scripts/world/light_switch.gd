class_name LightSwitch
extends Interactable
## Toggles a WorldLight by flipping its world-state key.

@export var light_key: String = ""


func _ready() -> void:
	state_key = light_key
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.09, 0.13, 0.03)
	mi.mesh = bm
	mi.material_override = Greybox.mat(Color(0.75, 0.72, 0.64), 0.5)
	add_child(mi)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.2, 0.25, 0.1)
	cs.shape = shape
	add_child(cs)
	super._ready()


func get_prompt() -> String:
	return "Light switch"


func server_interact(_peer_id: int) -> void:
	# The click is played by the WorldLight on every peer when state changes.
	WorldState.server_set(light_key, not WorldState.get_value(light_key, false))
