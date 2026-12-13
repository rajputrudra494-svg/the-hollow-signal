class_name Door
extends Interactable
## Hinged door. This body is the panel; its parent Node3D is the hinge.
## Open/closed lives in WorldState, so every peer (and late joiners) agree.

@export var size := Vector3(1.1, 2.15, 0.06)
@export var open_angle_deg := 100.0 # positive swings inward (-Z)
@export var locked := false
var _tween: Tween


func _ready() -> void:
	if state_key == "":
		state_key = "door/%s" % interact_id
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = Greybox.mat(Color(0.30, 0.24, 0.19), 0.8)
	mi.position = Vector3(size.x * 0.5, size.y * 0.5, 0)
	add_child(mi)
	var knob := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.035
	sm.height = 0.07
	knob.mesh = sm
	knob.material_override = Greybox.mat(Color(0.55, 0.5, 0.4), 0.35, 0.8)
	knob.position = Vector3(size.x - 0.1, 1.0, 0.06)
	add_child(knob)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	cs.position = mi.position
	add_child(cs)
	super._ready()


func get_prompt() -> String:
	if locked:
		return "Locked"
	return "Close door" if WorldState.get_value(state_key, false) else "Open door"


func server_can_interact(_peer_id: int) -> bool:
	return not locked


func server_interact(_peer_id: int) -> void:
	WorldState.server_set(state_key, not WorldState.get_value(state_key, false))


## Used by the Horror Director: slam shut regardless of who is near.
func server_force(open: bool) -> void:
	WorldState.server_set(state_key, open)


func _on_state(_key: String, value: Variant) -> void:
	var hinge := get_parent() as Node3D
	var target := deg_to_rad(open_angle_deg) if value else 0.0
	if _tween:
		_tween.kill()
	_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_tween.tween_property(hinge, "rotation:y", target, 0.6 if value else 0.25)
