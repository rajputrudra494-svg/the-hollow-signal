class_name EvidencePickup
extends Interactable
## A document/object that becomes shared team evidence when picked up.
## Whoever finds it, everyone's journal gets it (shared investigation).

@export var evidence_id: String = ""
@export var title: String = "Note"
@export_multiline var body: String = ""
## confirmed | observation | contradiction  (see design doc: Evidence system)
@export var category: String = "confirmed"
@export var size := Vector3(0.21, 0.004, 0.29)


func _ready() -> void:
	state_key = "evidence/%s" % evidence_id
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = Greybox.mat(Color(0.82, 0.78, 0.66), 0.95)
	add_child(mi)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size + Vector3(0.08, 0.08, 0.08)
	cs.shape = shape
	add_child(cs)
	super._ready()


func get_prompt() -> String:
	return "Take: %s" % title


func server_can_interact(_peer_id: int) -> bool:
	return not WorldState.has(state_key)


func server_interact(peer_id: int) -> void:
	WorldState.server_set(state_key, {
		"title": title, "body": body, "category": category,
		"found_by": Session.get_player_name(peer_id),
	})


func _on_state(_key: String, value: Variant) -> void:
	if value:
		visible = false
		collision_layer = 0
		var local := Game.get_local_player()
		if local and local.has_method("on_evidence_found"):
			local.on_evidence_found(value)
