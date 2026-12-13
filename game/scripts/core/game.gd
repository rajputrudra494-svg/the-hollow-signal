extends Node
## Scene flow + lookups shared by every system. Knows nothing about sockets.

signal level_ready(level: Node)
signal returned_to_menu(message: String)

var current_level: Node = null
var last_menu_message: String = ""


func load_level(path: String) -> void:
	current_level = null
	get_tree().change_scene_to_file(path)


## Called by the level root in _ready().
func notify_level_ready(level: Node) -> void:
	current_level = level
	level_ready.emit(level)


func return_to_menu(message: String = "") -> void:
	last_menu_message = message
	current_level = null
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file(GameConfig.MAIN_MENU)
	returned_to_menu.emit(message)


func get_player_node(peer_id: int) -> Node3D:
	if current_level == null:
		return null
	var players := current_level.get_node_or_null("Players")
	if players == null:
		return null
	return players.get_node_or_null(str(peer_id)) as Node3D


func get_local_player() -> Node3D:
	return get_player_node(multiplayer.get_unique_id())


func is_in_level() -> bool:
	return current_level != null and is_instance_valid(current_level)
