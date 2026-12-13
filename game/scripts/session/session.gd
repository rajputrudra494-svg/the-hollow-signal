extends Node
## Session management: who is in the investigation, admission rules,
## seat reservations for reconnection. Host-authoritative; clients receive
## a read-only copy. Works identically for solo (one local player, id 1).

signal players_changed
signal player_added(peer_id: int)
signal player_removed(peer_id: int)

const TOKEN_PATH := "user://player_token.txt"

## peer_id -> {name, slot, token}
var players: Dictionary = {}
var max_players: int = 1
var _password: String = ""
## peer_id -> true while a joining peer is authenticating (counts as a seat)
var _pending: Dictionary = {}
## peer_id -> hello message accepted during admission
var _admitted: Dictionary = {}
## token -> {name, slot, position, yaw, left_at}
var _reservations: Dictionary = {}
var _token: String = ""
var local_slot: int = 0


func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)


# ------------------------------------------------------------- lifecycle --

func begin(max_count: int, password: String) -> void:
	players.clear()
	_pending.clear()
	_admitted.clear()
	_reservations.clear()
	max_players = max_count
	_password = password
	local_slot = 0
	# The host (or solo player) is always peer 1, slot 0.
	players[1] = {"name": _unique_name(Settings.player_name), "slot": 0, "token": get_player_token()}
	players_changed.emit()


func end() -> void:
	players.clear()
	_pending.clear()
	_admitted.clear()
	players_changed.emit()


func get_player_token() -> String:
	if AutoTest.token_override != "":
		return AutoTest.token_override
	if _token != "":
		return _token
	if FileAccess.file_exists(TOKEN_PATH):
		_token = FileAccess.get_file_as_string(TOKEN_PATH).strip_edges()
	if _token.length() < 16:
		var crypto := Crypto.new()
		_token = crypto.generate_random_bytes(16).hex_encode()
		var f := FileAccess.open(TOKEN_PATH, FileAccess.WRITE)
		if f:
			f.store_string(_token)
	return _token


func player_count() -> int:
	return players.size()


func get_player_name(peer_id: int) -> String:
	return players.get(peer_id, {}).get("name", "?")


func get_player_slot(peer_id: int) -> int:
	return players.get(peer_id, {}).get("slot", 0)


# ------------------------------------------------------------- admission --

func mark_pending(peer_id: int) -> void:
	_pending[peer_id] = true


func clear_pending(peer_id: int) -> void:
	_pending.erase(peer_id)
	_admitted.erase(peer_id)


## Host only. Returns the reply sent to the joining client.
func evaluate_admission(peer_id: int, hello: Dictionary) -> Dictionary:
	var refuse := func(reason: String) -> Dictionary:
		_pending.erase(peer_id)
		print("[Session] refused peer %d: %s" % [peer_id, reason])
		return {"ok": false, "reason": reason}
	if int(hello.get("protocol", -1)) != GameConfig.PROTOCOL_VERSION:
		return refuse.call("Version mismatch: host runs %s. Update both games to the same version." % GameConfig.GAME_VERSION)
	if _password != "" and String(hello.get("password", "")) != _password:
		return refuse.call("Wrong session password.")
	var seats_taken := players.size() + _admitted.size()
	if seats_taken >= max_players:
		return refuse.call("The session is full (%d/%d investigators)." % [players.size(), max_players])
	var token := String(hello.get("token", ""))
	var player_name := _unique_name(String(hello.get("name", "Investigator")))
	var slot := _free_slot()
	if _reservations.has(token) and not _token_connected(token):
		slot = int(_reservations[token].slot)
		if _slot_in_use(slot):
			slot = _free_slot()
	_admitted[peer_id] = {"name": player_name, "slot": slot, "token": token}
	return {
		"ok": true,
		"level": GameConfig.PROTOTYPE_LEVEL,
		"slot": slot,
		"name": player_name,
		"max_players": max_players,
	}


## Client: store what the host assigned us.
func accept_assignment(msg: Dictionary) -> void:
	local_slot = int(msg.get("slot", 0))
	max_players = int(msg.get("max_players", max_players))


func _on_peer_connected(peer_id: int) -> void:
	if not multiplayer.is_server():
		return
	var info: Dictionary = _admitted.get(peer_id, {})
	_admitted.erase(peer_id)
	_pending.erase(peer_id)
	if info.is_empty():
		# Should be impossible with auth enabled; never trust it.
		(multiplayer as SceneMultiplayer).disconnect_peer(peer_id)
		return
	players[peer_id] = info
	print("[Session] %s joined as peer %d (slot %d). %d/%d" % [info.name, peer_id, info.slot, players.size(), max_players])
	WorldState.send_snapshot_to(peer_id)
	_broadcast_players()
	player_added.emit(peer_id)


func _on_peer_disconnected(peer_id: int) -> void:
	if not multiplayer.is_server():
		return
	_admitted.erase(peer_id)
	_pending.erase(peer_id)
	if not players.has(peer_id):
		return
	var info: Dictionary = players[peer_id]
	var reservation := {"name": info.name, "slot": info.slot, "left_at": Time.get_ticks_msec() / 1000.0}
	var node := Game.get_player_node(peer_id)
	if node:
		reservation["position"] = node.global_position
		reservation["yaw"] = node.rotation.y
	_reservations[info.token] = reservation
	players.erase(peer_id)
	print("[Session] %s left (peer %d). Seat kept %ds." % [info.name, peer_id, int(GameConfig.RESERVATION_SECONDS)])
	WorldState.release_locks_for(peer_id)
	player_removed.emit(peer_id)
	_broadcast_players()


## Where should this player's body appear? Uses their reserved seat if they
## are reconnecting, so a dropped connection does not reset their progress.
func get_spawn_info(peer_id: int) -> Dictionary:
	var info: Dictionary = players.get(peer_id, {})
	var token := String(info.get("token", ""))
	if _reservations.has(token):
		var r: Dictionary = _reservations[token]
		_reservations.erase(token)
		if Time.get_ticks_msec() / 1000.0 - float(r.left_at) <= GameConfig.RESERVATION_SECONDS and r.has("position"):
			return {"restored": true, "position": r.position, "yaw": r.yaw}
	return {"restored": false}


var _broadcast_queued := false


## Coalesced to the end of the frame: when several players drop in the same
## network poll, we send one update after ENet has processed all of them,
## instead of sending to peers that are already gone.
func _broadcast_players() -> void:
	players_changed.emit()
	if not _broadcast_queued:
		_broadcast_queued = true
		_send_players.call_deferred()


func _send_players() -> void:
	_broadcast_queued = false
	if not multiplayer.is_server() or not Net.is_online():
		return
	# Reconnect tokens never leave the host: a client that learned another
	# player's token could claim their seat.
	var public := {}
	for id: int in players:
		public[id] = {"name": players[id].name, "slot": players[id].slot, "token": ""}
	_rpc_players.rpc(public)


@rpc("authority", "call_remote", "reliable")
func _rpc_players(data: Dictionary) -> void:
	players = data
	players_changed.emit()


# --------------------------------------------------------------- helpers --

func _free_slot() -> int:
	for s in GameConfig.MAX_PLAYERS:
		if not _slot_in_use(s):
			return s
	return 0


func _slot_in_use(slot: int) -> bool:
	for p in players.values():
		if int(p.slot) == slot:
			return true
	for p in _admitted.values():
		if int(p.slot) == slot:
			return true
	return false


func _token_connected(token: String) -> bool:
	for p in players.values():
		if p.token == token:
			return true
	return false


func _unique_name(wanted: String) -> String:
	var base := wanted.strip_edges().substr(0, 20)
	if base.is_empty():
		base = "Investigator"
	var taken: Array = []
	for p in players.values():
		taken.append(p.name)
	for p in _admitted.values():
		taken.append(p.name)
	var candidate := base
	var n := 2
	while candidate in taken:
		candidate = "%s %d" % [base, n]
		n += 1
	return candidate
