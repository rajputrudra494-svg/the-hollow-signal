extends Node
## Transport layer. The ONLY script that knows which network technology is
## used. Today: ENet (direct UDP). Solo uses OfflineMultiplayerPeer, so every
## gameplay system runs the exact same "host" code path with no socket open.
##
## To migrate later (dedicated server, Steam, EOS, WebRTC relay), replace the
## peer creation in host()/join(); Session, WorldState, Director and gameplay
## talk to Godot's MultiplayerAPI and never to ENet directly.

enum Mode { NONE, SOLO, HOST, CLIENT }

signal status_changed(text: String)
signal join_failed(reason: String)

var mode: Mode = Mode.NONE
var port: int = GameConfig.DEFAULT_PORT
var _client_hello: Dictionary = {}
var _pending_join_ok: bool = false
var _refused: Dictionary = {} # peer -> true until they are gone


func _ready() -> void:
	multiplayer.server_disconnected.connect(_on_server_disconnected)
	multiplayer.connection_failed.connect(_on_connection_failed)
	Game.level_ready.connect(_on_level_ready)


func is_online() -> bool:
	return mode == Mode.HOST or mode == Mode.CLIENT


# ---------------------------------------------------------------- solo ----

func start_solo() -> void:
	_reset_peer()
	mode = Mode.SOLO
	Session.begin(1, "")
	Game.load_level(GameConfig.PROTOTYPE_LEVEL)


# ---------------------------------------------------------------- host ----

func host(listen_port: int, max_players: int, password: String) -> Error:
	_reset_peer()
	max_players = clampi(max_players, 2, GameConfig.MAX_PLAYERS)
	var peer := ENetMultiplayerPeer.new()
	# "*" binds IPv4 and IPv6 where the OS supports dual stack.
	peer.set_bind_ip("*")
	# One spare ENet slot so a 7th player can be told "session full"
	# politely instead of timing out. Admission enforces the real limit.
	var err := peer.create_server(listen_port, max_players)
	if err != OK:
		status_changed.emit("Could not open UDP port %d (error %d). Is another session running?" % [listen_port, err])
		return err
	port = listen_port
	multiplayer.multiplayer_peer = peer
	_configure_auth()
	mode = Mode.HOST
	Session.begin(max_players, password)
	status_changed.emit("Hosting on UDP port %d" % port)
	Game.load_level(GameConfig.PROTOTYPE_LEVEL)
	return OK


# ---------------------------------------------------------------- join ----

## address may be an IPv4/IPv6 address, a hostname, or a room code.
func join(address: String, join_port: int, player_name: String, password: String) -> Error:
	_reset_peer()
	var target := address.strip_edges()
	var decoded := RoomCode.decode(target)
	if not decoded.is_empty():
		target = decoded.address
		join_port = decoded.port
	target = target.trim_prefix("[").trim_suffix("]")
	if target.is_empty():
		join_failed.emit("Enter an address or room code.")
		return ERR_INVALID_PARAMETER
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(target, join_port)
	if err != OK:
		join_failed.emit("Could not start connection (error %d)." % err)
		return err
	port = join_port
	multiplayer.multiplayer_peer = peer
	_configure_auth()
	mode = Mode.CLIENT
	_pending_join_ok = false
	_client_hello = {
		"protocol": AutoTest.protocol_override if AutoTest.protocol_override >= 0 else GameConfig.PROTOCOL_VERSION,
		"version": GameConfig.GAME_VERSION,
		"name": player_name,
		"token": Session.get_player_token(),
		"password": password,
	}
	status_changed.emit("Connecting to host…")
	return OK


func leave(message: String = "") -> void:
	if mode == Mode.HOST:
		NetDiagnostics.close_port()
	_reset_peer()
	Session.end()
	WorldState.reset()
	if Game.is_in_level() or message != "":
		Game.return_to_menu(message)


## Round-trip time to the host in ms (clients only), or -1.
func get_host_rtt_ms() -> int:
	var enet := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if enet == null or mode != Mode.CLIENT:
		return -1
	var p := enet.get_peer(1)
	if p == null:
		return -1
	return int(p.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME))


# ---------------------------------------------------------- admission ----

func _configure_auth() -> void:
	var sm := multiplayer as SceneMultiplayer
	sm.auth_timeout = GameConfig.AUTH_TIMEOUT
	sm.auth_callback = _on_auth_message
	# Clients only ever talk to the host; the host relays what it chooses.
	sm.server_relay = true
	if not sm.peer_authenticating.is_connected(_on_peer_authenticating):
		sm.peer_authenticating.connect(_on_peer_authenticating)
		sm.peer_authentication_failed.connect(_on_peer_authentication_failed)


func _on_peer_authenticating(peer_id: int) -> void:
	var sm := multiplayer as SceneMultiplayer
	if mode == Mode.CLIENT and peer_id == 1:
		sm.send_auth(1, var_to_bytes(_client_hello))
		status_changed.emit("Connected. Asking to join…")
	elif mode == Mode.HOST:
		Session.mark_pending(peer_id)


func _on_peer_authentication_failed(peer_id: int) -> void:
	_refused.erase(peer_id)
	if mode == Mode.HOST:
		Session.clear_pending(peer_id)
	elif peer_id == 1:
		_fail_join("Joining timed out during admission.")


func _on_auth_message(peer_id: int, data: PackedByteArray) -> void:
	var msg = bytes_to_var(data)
	if typeof(msg) != TYPE_DICTIONARY:
		return
	var sm := multiplayer as SceneMultiplayer
	if mode == Mode.HOST:
		var verdict: Dictionary = Session.evaluate_admission(peer_id, msg)
		sm.send_auth(peer_id, var_to_bytes(verdict))
		if verdict.ok:
			sm.complete_auth(peer_id)
		else:
			# Let the refusal packet flush before dropping the peer — unless
			# the client already hung up after reading it.
			_refused[peer_id] = true
			get_tree().create_timer(0.5).timeout.connect(func() -> void:
				if _refused.has(peer_id) and mode == Mode.HOST:
					_refused.erase(peer_id)
					sm.disconnect_peer(peer_id))
	elif mode == Mode.CLIENT and peer_id == 1:
		if not msg.get("ok", false):
			_fail_join(String(msg.get("reason", "The host refused the connection.")))
			return
		Session.accept_assignment(msg)
		_pending_join_ok = true
		status_changed.emit("Admitted. Loading Vesper…")
		Game.load_level(String(msg.get("level", GameConfig.PROTOTYPE_LEVEL)))


func _on_level_ready(_level: Node) -> void:
	# A joining client finishes admission only once its level exists, so the
	# host never replicates players into a scene the client hasn't loaded.
	if mode == Mode.CLIENT and _pending_join_ok:
		_pending_join_ok = false
		(multiplayer as SceneMultiplayer).complete_auth(1)


func _fail_join(reason: String) -> void:
	_reset_peer()
	Session.end()
	join_failed.emit(reason)
	if Game.is_in_level():
		Game.return_to_menu(reason)


func _on_connection_failed() -> void:
	_fail_join("Could not reach the host. Check the address, port, firewall and port forwarding (see docs/networking).")


func _on_server_disconnected() -> void:
	leave("The host ended the session or the connection was lost.")


func _reset_peer() -> void:
	if multiplayer.multiplayer_peer and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
		multiplayer.multiplayer_peer.close()
	var sm := multiplayer as SceneMultiplayer
	sm.auth_callback = Callable()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	mode = Mode.NONE
	_pending_join_ok = false
	_refused.clear()
