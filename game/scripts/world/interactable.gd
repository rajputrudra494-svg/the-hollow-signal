class_name Interactable
extends StaticBody3D
## Base for anything the player can Use. Lives on collision layer 3
## ("interactables") so the player's look-ray finds it; walls on layer 1
## block the ray, so you can't use things through walls.
##
## Subclasses override:
##   get_prompt()            -> text shown on the HUD (local)
##   server_can_interact(id) -> host-side rule check
##   server_interact(id)     -> host-side effect (mutate WorldState)
##   _on_state(key, value)   -> every peer reacts to state changes visually

@export var interact_id: StringName = &""
@export var state_key: String = ""


func _ready() -> void:
	collision_layer = 1 | 4
	collision_mask = 0
	if interact_id == &"":
		interact_id = StringName(String(get_path()))
	WorldState.register_interactable(self)
	WorldState.changed.connect(_on_world_changed)
	if state_key != "" and WorldState.has(state_key):
		_on_state(state_key, WorldState.get_value(state_key))


func _exit_tree() -> void:
	WorldState.unregister_interactable(self)


func get_prompt() -> String:
	return "Use"


func server_can_interact(_peer_id: int) -> bool:
	return true


func server_interact(_peer_id: int) -> void:
	pass


func _on_world_changed(key: String, value: Variant) -> void:
	if key == state_key:
		_on_state(key, value)


func _on_state(_key: String, _value: Variant) -> void:
	pass
