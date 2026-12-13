extends Node
## Automated end-to-end tests, driven from the command line. Inactive in a
## normal launch. Run everything with:  python tools/run_net_tests.py
##
##   --autotest=solo                         full solo flow, no sockets
##   --autotest=host --expect=N [--port=P]   host waits for N total players,
##                                           drives the scenario, verifies
##   --autotest=client --index=I [--port=P]  scripted client
##        [--protocol=X] [--expect-refusal=TEXT]
##   --autotest=screenshot --out=DIR         windowed solo, FPS + screenshots
##   --net-diagnose                          read-only router/NAT check

var protocol_override := -1
var token_override := ""
var active := false

var _args: Dictionary = {}
var _events_seen: Array[String] = []
var _reports: Dictionary = {}
var _failures: Array[String] = []
var _index := 0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		_args[kv[0]] = kv[1] if kv.size() > 1 else "true"
	if _args.has("protocol"):
		protocol_override = int(_args.protocol)
	_index = int(_args.get("index", "0"))
	if _args.has("autotest"):
		active = true
		token_override = "test-token-%d" % _index
		Settings.set_deferred("player_name", ("Host" if _args.autotest == "host" else "Tester%d" % _index))
		_run.call_deferred(String(_args.autotest))
	elif _args.has("net-diagnose"):
		_diagnose.call_deferred()


func record_horror_event(event_id: String) -> void:
	_events_seen.append(event_id)


# ------------------------------------------------------------- runner ----

func _run(mode: String) -> void:
	await get_tree().process_frame
	Settings.player_name = "Host" if mode == "host" else "Tester%d" % _index
	var timeout := get_tree().create_timer(float(_args.get("timeout", "240")))
	timeout.timeout.connect(func() -> void:
		_log("TIMEOUT")
		get_tree().quit(3))
	match mode:
		"solo":
			await _solo()
		"host":
			await _host()
		"client":
			await _client()
		"screenshot":
			await _screenshot()


func _log(t: String) -> void:
	print("[AutoTest:%s%s] %s" % [_args.get("autotest", ""), "" if _args.get("autotest") != "client" else str(_index), t])


func _check(cond: bool, what: String) -> void:
	if cond:
		_log("ok   " + what)
	else:
		_log("FAIL " + what)
		_failures.append(what)


func _finish() -> void:
	if _failures.is_empty():
		_log("RESULT PASS")
		get_tree().quit(0)
	else:
		_log("RESULT FAIL (%d): %s" % [_failures.size(), "; ".join(_failures)])
		get_tree().quit(1)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _wait_until(cond: Callable, seconds: float) -> bool:
	var t := 0.0
	while t < seconds:
		if cond.call():
			return true
		await get_tree().create_timer(0.1).timeout
		t += 0.1
	return cond.call()


func _local() -> Node3D:
	return Game.get_local_player()


func _director() -> HorrorDirector:
	return Game.current_level.get_node("HorrorDirector") if Game.is_in_level() else null


# --------------------------------------------------------------- solo ----

func _solo() -> void:
	Net.start_solo()
	_check(await _wait_until(func() -> bool: return _local() != null, 20.0), "solo: local player spawned")
	_check(multiplayer.multiplayer_peer is OfflineMultiplayerPeer, "solo: no network socket (OfflineMultiplayerPeer)")
	_check(multiplayer.is_server(), "solo: local machine is the authority (same code path as host)")
	await _scenario_local_actions()
	_check(WorldState.get_value("door/field_office", false) == true, "solo: door opened through WorldState")
	_check(WorldState.has("evidence/letter_field_office"), "solo: evidence collected")
	_local().teleport_to(Vector3(18, 0.2, 0))
	await _wait(8.0)
	_check("streetlights_wake" in _events_seen, "solo: shared horror beat presented")
	_check(WorldState.get_value("light/street_office", false) == true, "solo: beat left a persistent world change")
	_check(WorldState.get_value("door/field_office", true) == false, "solo: director slammed the door shut")
	_director().debug_prime()
	_local().teleport_to(Vector3(-8, 0.2, -10.5))
	await _wait(2.0)
	_check("peripheral_figure" in _events_seen, "solo: individual (targeted) event reaches a solo player")
	_finish()


## Open the office door and take the letter, as the local player.
func _scenario_local_actions() -> void:
	_local().teleport_to(Vector3(-8.0, 0.2, -4.6))
	await _wait(0.5)
	WorldState.request_interact("field_office")
	await _wait(1.0)
	_local().teleport_to(Vector3(-5.8, 0.2, -11.6))
	await _wait(0.5)
	WorldState.request_interact("letter_field_office")
	await _wait(1.0)


# --------------------------------------------------------------- host ----

func _host() -> void:
	var expect := int(_args.get("expect", "2"))
	var port := int(_args.get("port", str(GameConfig.DEFAULT_PORT)))
	_check(Net.host(port, maxi(expect, 2), "") == OK, "host: ENet server started on UDP %d" % port)
	_check(await _wait_until(func() -> bool: return _local() != null, 20.0), "host: own player spawned")
	_log("waiting for %d players…" % expect)
	_check(await _wait_until(func() -> bool: return Session.player_count() >= expect, 120.0), "host: %d/%d players admitted" % [Session.player_count(), expect])
	# Window for the runner's refusal tests (session full / wrong version).
	await _wait(float(_args.get("hold", "0")))
	await _wait(3.0)
	var clients := Session.players.keys().filter(func(id: int) -> bool: return id != 1)
	clients.sort()
	# 1. Movement sync: every client moved itself to a known spot.
	for id: int in clients:
		var p := Game.get_player_node(id)
		var idx := Session.get_player_slot(id)
		var want := Vector3(-12.0 + idx * 1.6, 0.2, 2.0)
		_check(p != null and p.global_position.distance_to(want) < 0.6, "host: sees %s at its reported position (Δ %.2fm)" % [Session.get_player_name(id), p.global_position.distance_to(want) if p else -1.0])
	# 2. Host opens the door (host-side interaction).
	_local().teleport_to(Vector3(-8.0, 0.2, -4.6))
	await _wait(0.5)
	WorldState.request_interact("field_office")
	await _wait(0.5)
	_local().teleport_to(Vector3(-18.0, 0.2, 0.0))
	# 3. A client picks up evidence (client -> host request -> broadcast).
	var picker: int = clients[0]
	_cmd.rpc_id(picker, "take_letter", {})
	_check(await _wait_until(func() -> bool: return WorldState.has("evidence/letter_field_office"), 10.0), "host: client interaction validated and applied")
	# 4. A client walks to the east end -> shared horror beat.
	var walker: int = clients[clients.size() - 1]
	_cmd.rpc_id(walker, "go_east", {})
	await _wait(8.0)
	_check("streetlights_wake" in _events_seen, "host: shared beat also presented on host")
	# 5. Targeted event: one client alone in the office.
	_director().debug_prime()
	_cmd.rpc_id(picker, "enter_office", {})
	await _wait(2.5)
	_check(not ("peripheral_figure" in _events_seen), "host: targeted event NOT shown to host")
	# 6. Reports from everyone.
	_reports.clear()
	_cmd.rpc("report", {})
	await _wait_until(func() -> bool: return _reports.size() >= clients.size(), 10.0)
	_check(_reports.size() == clients.size(), "host: all clients reported (%d/%d)" % [_reports.size(), clients.size()])
	for id: int in _reports:
		var r: Dictionary = _reports[id]
		var who := Session.get_player_name(id)
		_check(r.door_open == false, "%s: door state matches host (slammed shut)" % who)
		_check(r.has_letter, "%s: shared evidence present" % who)
		_check(r.street_office_light, "%s: persistent horror change present" % who)
		_check("streetlights_wake" in r.events, "%s: saw shared horror beat" % who)
		_check(("peripheral_figure" in r.events) == (id == picker), "%s: targeted event only for its target" % who)
		_check(int(r.player_nodes) == expect, "%s: sees all %d players" % [who, expect])
	# 7. Reconnection: the last client drops and comes back.
	if clients.size() >= 1:
		var rc: int = clients[clients.size() - 1]
		var rc_name := Session.get_player_name(rc)
		_cmd.rpc_id(rc, "reconnect", {})
		_check(await _wait_until(func() -> bool: return Session.player_count() == expect - 1, 15.0), "host: noticed %s disconnect" % rc_name)
		_check(await _wait_until(func() -> bool: return Game.get_player_node(rc) == null, 3.0), "host: disconnected body removed")
		_check(await _wait_until(func() -> bool: return Session.player_count() == expect, 40.0), "host: %s rejoined" % rc_name)
		await _wait(2.0)
		var new_id := -1
		for id: int in Session.players:
			if Session.get_player_name(id) == rc_name:
				new_id = id
		var p := Game.get_player_node(new_id)
		_check(p != null and p.global_position.distance_to(Vector3(1.5, 0.2, 3.8)) < 1.0, "host: %s's seat restored at last position (seen at %s)" % [rc_name, str(p.global_position) if p else "none"])
		_reports.clear()
		_cmd.rpc_id(new_id, "report", {})
		await _wait_until(func() -> bool: return _reports.has(new_id), 10.0)
		var r: Dictionary = _reports.get(new_id, {})
		_check(r.get("has_letter", false) and r.get("street_office_light", false), "%s: snapshot restored world state after reconnect" % rc_name)
	# 8. Let refusal tests (run by the runner) finish, then end.
	await _wait(float(_args.get("linger", "0")))
	_cmd.rpc("quit", {})
	await _wait(1.0)
	_finish()


# ------------------------------------------------------------- client ----

func _client() -> void:
	var port := int(_args.get("port", str(GameConfig.DEFAULT_PORT)))
	if _args.has("expect-refusal"):
		var reason := [""]
		Net.join_failed.connect(func(t: String) -> void: reason[0] = t)
		Net.join("127.0.0.1", port, Settings.player_name, "")
		await _wait_until(func() -> bool: return reason[0] != "", 30.0)
		_check(reason[0].to_lower().contains(String(_args["expect-refusal"]).to_lower()), "client: refused as expected → \"%s\"" % reason[0])
		_finish()
		return
	await _wait(float(_args.get("delay", "0")))
	var addr := String(_args.get("addr", "127.0.0.1"))
	if _args.has("roomcode"):
		addr = RoomCode.encode(addr, port) # exercise the room-code path
		_log("joining with room code " + addr)
	Net.join(addr, port, Settings.player_name, "")
	_check(await _wait_until(func() -> bool: return _local() != null and _local().sync_placed, 60.0), "client: admitted, level loaded, own player spawned and placed")
	await _wait(0.5)
	_local().teleport_to(Vector3(-12.0 + Session.local_slot * 1.6, 0.2, 2.0))
	# From here the host drives us through _cmd().


@rpc("authority", "call_remote", "reliable")
func _cmd(command: String, _data: Dictionary) -> void:
	if not active:
		return
	_log("command: " + command)
	match command:
		"take_letter":
			_local().teleport_to(Vector3(-5.8, 0.2, -11.6))
			await _wait(0.6)
			WorldState.request_interact("letter_field_office")
			await _wait(0.8)
			_local().teleport_to(Vector3(-12.0 + Session.local_slot * 1.6, 0.2, 2.0))
		"go_east":
			_local().teleport_to(Vector3(18, 0.2, 0))
			await _wait(1.0)
			_local().teleport_to(Vector3(-12.0 + Session.local_slot * 1.6, 0.2, 2.0))
		"enter_office":
			_local().teleport_to(Vector3(-8.0, 0.2, -10.5))
		"report":
			var players := Game.current_level.get_node("Players").get_child_count() if Game.is_in_level() else 0
			_report.rpc_id(1, {
				"door_open": WorldState.get_value("door/field_office", false),
				"has_letter": WorldState.has("evidence/letter_field_office"),
				"street_office_light": WorldState.get_value("light/street_office", false),
				"events": _events_seen,
				"player_nodes": players,
			})
		"reconnect":
			_local().teleport_to(Vector3(1.5, 0.2, 3.8))
			await _wait(1.0)
			Net.leave("")
			await _wait(2.0)
			_events_seen.clear()
			Net.join(String(_args.get("addr", "127.0.0.1")), Net.port, Settings.player_name, "")
		"quit":
			# Leave the way a real player does (menu -> Leave), then exit.
			# --quit-stagger spaces departures out (diagnostic for the
			# simultaneous-disconnect engine log noise, see docs/networking).
			await _wait(float(_args.get("quit-stagger", "0")) * _index)
			Net.leave("")
			await _wait(0.5)
			_finish()


@rpc("any_peer", "call_remote", "reliable")
func _report(data: Dictionary) -> void:
	if active and multiplayer.is_server():
		_reports[multiplayer.get_remote_sender_id()] = data


# --------------------------------------------------------- screenshot ----

func _screenshot() -> void:
	var out := String(_args.get("out", "user://screens"))
	DirAccess.make_dir_recursive_absolute(out)
	Net.start_solo()
	await _wait_until(func() -> bool: return _local() != null, 20.0)
	_log("GPU: %s | %s" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_api_version()])
	_log("Resolution: %s" % str(get_viewport().get_visible_rect().size))
	var shots := [
		["street", Vector3(-17.0, 0.2, 1.5), -PI / 2.0, 0.0],
		["office_door", Vector3(-8.0, 0.2, -2.0), 0.0, 0.05],
		["office_inside", Vector3(-7.0, 0.2, -7.0), deg_to_rad(25), -0.15],
	]
	for s in shots:
		var p := _local()
		p.teleport_to(s[1], s[2])
		p.head.rotation.x = s[3]
		if s[0] == "office_inside":
			WorldState.server_set("door/field_office", true)
			WorldState.server_set("light/field_office", true)
			WorldState.server_set("radio/field_radio", true)
		await _wait(2.0)
		var frames := Engine.get_frames_drawn()
		var t0 := Time.get_ticks_msec()
		await _wait(4.0)
		var fps := (Engine.get_frames_drawn() - frames) * 1000.0 / float(Time.get_ticks_msec() - t0)
		var img := get_viewport().get_texture().get_image()
		var path := out.path_join("%s.png" % s[0])
		img.save_png(path)
		_log("%s: %.1f fps average → %s" % [s[0], fps, path])
	_finish()


# ---------------------------------------------------------- diagnose ----

func _diagnose() -> void:
	print("[NetDiagnose] LAN/IPv6 addresses found: %d private IPv4, %d global IPv6" % [
		Array(NetDiagnostics.lan_addresses()).filter(func(a: String) -> bool: return not a.contains(":")).size(),
		Array(NetDiagnostics.lan_addresses()).filter(func(a: String) -> bool: return a.contains(":")).size()])
	NetDiagnostics.diagnose_async(func(r: Dictionary) -> void:
		# Never print the full public address: it is personal data.
		var masked := "(none)"
		if r.wan != "":
			masked = r.wan.split(".")[0] + ".x.x.x" if not r.wan.contains(":") else "ipv6"
		print("[NetDiagnose] UPnP gateway: %s | WAN address class: %s (%s)" % [r.upnp, r.kind, masked])
		print("[NetDiagnose] %s" % NetDiagnostics.describe(r.kind))
		get_tree().quit(0))
