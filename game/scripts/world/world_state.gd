extends Node
## Authoritative shared world state: doors, switches, lights, puzzle steps,
## evidence, story flags. One flat key/value store owned by the host.
##
## Clients NEVER write state. They ask: request_interact(id). The host
## validates (player exists, close enough, not on cooldown, object allows
## it), mutates state, and broadcasts the change. Late joiners and
## reconnecting players receive a full snapshot.
##
## Key convention:  "<domain>/<id>"  e.g. door/field_office, evidence/letter_01,
## light/streetlamp_03, horror/streetlights_woke, puzzle/radio_freq.
## Solo runs the same code: the local player is the host.

signal changed(key: String, value: Variant)
signal snapshot_applied

var _data: Dictionary = {}
var _interactables: Dictionary = {} # id -> Interactable
var _cooldowns: Dictionary = {}     # id -> msec
## Interactables a player is "holding" (puzzle UI, carried item). Released
## automatically when that player disconnects so nothing gets stuck.
var _locks: Dictionary = {}         # id -> peer_id


func reset() -> void:
	_data.clear()
	_locks.clear()
	_cooldowns.clear()


func get_value(key: String, default: Variant = null) -> Variant:
	return _data.get(key, default)


func has(key: String) -> bool:
	return _data.has(key)


func keys_with_prefix(prefix: String) -> Array:
	return _data.keys().filter(func(k: String) -> bool: return k.begins_with(prefix))


# ------------------------------------------------------- interactables ----

func register_interactable(node: Node) -> void:
	_interactables[String(node.interact_id)] = node


func unregister_interactable(node: Node) -> void:
	if _interactables.get(String(node.interact_id)) == node:
		_interactables.erase(String(node.interact_id))


## Any peer (including solo/host) calls this when the player presses Use.
func request_interact(id: String) -> void:
	if multiplayer.is_server():
		_server_handle_interact(multiplayer.get_unique_id(), id)
	else:
		_rpc_request_interact.rpc_id(1, id)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_request_interact(id: String) -> void:
	if multiplayer.is_server():
		_server_handle_interact(multiplayer.get_remote_sender_id(), id)


func _server_handle_interact(peer_id: int, id: String) -> void:
	var target: Node = _interactables.get(id)
	var player := Game.get_player_node(peer_id)
	if target == null or player == null:
		return
	if player.global_position.distance_to(target.global_position) > GameConfig.INTERACT_VALIDATE_DISTANCE:
		print("[WorldState] rejected %s from peer %d: too far" % [id, peer_id])
		return
	var now := Time.get_ticks_msec()
	if now < int(_cooldowns.get(id, 0)):
		return
	if _locks.has(id) and _locks[id] != peer_id:
		return
	if not target.server_can_interact(peer_id):
		return
	_cooldowns[id] = now + 300
	target.server_interact(peer_id)


# ------------------------------------------------------------ mutation ----

## Host only.
func server_set(key: String, value: Variant) -> void:
	assert(multiplayer.is_server(), "Only the host mutates world state")
	if _data.get(key) == value and _data.has(key):
		return
	_data[key] = value
	changed.emit(key, value)
	_rpc_apply.rpc(key, value)


@rpc("authority", "call_remote", "reliable")
func _rpc_apply(key: String, value: Variant) -> void:
	_data[key] = value
	changed.emit(key, value)


func send_snapshot_to(peer_id: int) -> void:
	if multiplayer.is_server() and peer_id != 1:
		_rpc_snapshot.rpc_id(peer_id, _data)


@rpc("authority", "call_remote", "reliable")
func _rpc_snapshot(data: Dictionary) -> void:
	_data = data
	for k: String in _data:
		changed.emit(k, _data[k])
	snapshot_applied.emit()


func server_lock(id: String, peer_id: int) -> bool:
	if _locks.has(id) and _locks[id] != peer_id:
		return false
	_locks[id] = peer_id
	return true


func server_unlock(id: String) -> void:
	_locks.erase(id)


func release_locks_for(peer_id: int) -> void:
	for id in _locks.keys():
		if _locks[id] == peer_id:
			_locks.erase(id)


## Save data is just the host's world state (+ session progress later).
func to_save() -> Dictionary:
	return _data.duplicate(true)
