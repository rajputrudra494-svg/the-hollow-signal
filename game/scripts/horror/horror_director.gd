class_name HorrorDirector
extends Node
## The Horror Event Director (prototype version).
##
## DECIDES on the host, PRESENTS on each peer.
##  * Host: watches triggers, story flags, pacing (tension), cooldowns,
##    who is busy/isolated, and picks events + targets.
##  * Every peer: plays the presentation (lights, audio, figures, captions)
##    for events sent to it. Persistent consequences (a light that stays on,
##    a door that slammed) go through WorldState so late joiners see them.
##
## Scopes
##  SHARED   — everyone experiences it (major beats, environmental changes)
##  TARGETED — one player only (whispers, peripheral figures). Others get
##             nothing, which is the point: teammates can't confirm it.
##
## Player-count rule: the event BUDGET is per session timeline, not per
## player. Six players do not get six times the scares (which would make
## them noise), and a solo player gets the same cadence as a group.

enum Scope { SHARED, TARGETED }

const EVENTS := {
	"streetlights_wake": {"scope": Scope.SHARED, "min_tension": 0.0, "cooldown": 0.0, "once": true, "intensity": 4, "category": "environmental_change"},
	"whisper_name": {"scope": Scope.TARGETED, "min_tension": 0.35, "cooldown": 90.0, "once": false, "intensity": 2, "category": "audio"},
	"peripheral_figure": {"scope": Scope.TARGETED, "min_tension": 0.45, "cooldown": 120.0, "once": false, "intensity": 3, "category": "peripheral"},
	"distant_knock": {"scope": Scope.SHARED, "min_tension": 0.1, "cooldown": 50.0, "once": false, "intensity": 1, "category": "audio"},
}

const GLOBAL_GAP := 18.0 # seconds between any two director events
const TENSION_RISE_PER_SEC := 1.0 / 150.0

## Set by the level: points the presentation needs.
var field_office_door: Door
var field_office_window_outside := Vector3.ZERO
var streetlights: Array[WorldLight] = []
var office_lamp_outside: WorldLight
var hud_provider: Callable

# host-only state
var tension := 0.2
var _last_fired: Dictionary = {}
var _fired_once: Dictionary = {}
var _last_any := -999.0
var _last_targeted: Dictionary = {} # peer -> time
var _scripted_running := false
var _rng := RandomNumberGenerator.new()
var _ambient_timer := 0.0
var _elapsed := 0.0


func _ready() -> void:
	_rng.randomize()
	_ambient_timer = _rng.randf_range(35.0, 60.0)


func _process(delta: float) -> void:
	if not multiplayer.is_server() or not Game.is_in_level():
		return
	_elapsed += delta
	tension = minf(1.0, tension + TENSION_RISE_PER_SEC * delta)
	if AutoTest.active:
		return # spontaneous events off during automated tests (determinism)
	_ambient_timer -= delta
	if _ambient_timer <= 0.0:
		_ambient_timer = _rng.randf_range(40.0, 80.0)
		_try_ambient()
	if Engine.get_process_frames() % 60 == 0:
		_try_isolation_whisper()


# ---------------------------------------------------------------- host ----

## Test hook: makes the next eligible event fire immediately.
func debug_prime() -> void:
	tension = 1.0
	_last_any = -999.0


## Level triggers call this on the host.
func on_zone_entered(zone: String, peer_id: int) -> void:
	if not multiplayer.is_server():
		return
	match zone:
		"street_east":
			# Story gate: the street only "wakes" once the team has read the
			# letter in the field office (progress-aware, not random).
			if WorldState.has("evidence/letter_field_office"):
				_fire("streetlights_wake", 0)
		"field_office":
			if WorldState.get_value("horror/streetlights_woke", false) and _is_alone(peer_id, 7.0):
				_fire("peripheral_figure", peer_id)


func _try_ambient() -> void:
	var ids := Session.players.keys()
	if ids.is_empty():
		return
	_fire("distant_knock", 0)


func _try_isolation_whisper() -> void:
	if _elapsed < 45.0:
		return
	for id: int in Session.players:
		if _is_alone(id, 12.0):
			if _fire("whisper_name", id):
				return


func _can_fire(event_id: String, target: int) -> bool:
	var def: Dictionary = EVENTS[event_id]
	var now := _elapsed
	if def.once and _fired_once.has(event_id):
		return false
	if now - float(_last_fired.get(event_id, -9999.0)) < float(def.cooldown):
		return false
	if def.scope == Scope.SHARED and def.intensity >= 4:
		if _scripted_running:
			return false
	elif now - _last_any < GLOBAL_GAP or _scripted_running:
		return false
	if tension < float(def.min_tension):
		return false
	if def.scope == Scope.TARGETED:
		var p := Game.get_player_node(target)
		if p == null:
			return false
		# Never scare someone who is reading a document / in a puzzle UI.
		if p.sync_busy:
			return false
	return true


## Returns true if the event fired.
func _fire(event_id: String, target: int) -> bool:
	if not _can_fire(event_id, target):
		return false
	var def: Dictionary = EVENTS[event_id]
	_last_fired[event_id] = _elapsed
	_last_any = _elapsed
	if def.once:
		_fired_once[event_id] = true
	tension = maxf(0.0, tension - 0.15 * float(def.intensity))
	var seed_value := _rng.randi()
	print("[Director] %s -> %s (tension %.2f)" % [event_id, "everyone" if def.scope == Scope.SHARED else Session.get_player_name(target), tension])
	if def.scope == Scope.SHARED:
		_rpc_present.rpc(event_id, seed_value)
	else:
		_last_targeted[target] = _elapsed
		if target == multiplayer.get_unique_id():
			_present(event_id, seed_value)
		else:
			_rpc_present.rpc_id(target, event_id, seed_value)
	if event_id == "streetlights_wake":
		_host_streetlights_consequences()
	return true


## Persistent consequences of the major beat, on a host timeline.
func _host_streetlights_consequences() -> void:
	_scripted_running = true
	var tree := get_tree()
	await tree.create_timer(1.3).timeout
	for l in streetlights:
		WorldState.server_set(l.state_key, false)
	await tree.create_timer(3.2).timeout
	if field_office_door:
		field_office_door.server_force(false)
	await tree.create_timer(1.6).timeout
	if office_lamp_outside:
		WorldState.server_set(office_lamp_outside.state_key, true)
	WorldState.server_set("horror/streetlights_woke", true)
	_scripted_running = false


func _is_alone(peer_id: int, radius: float) -> bool:
	var me := Game.get_player_node(peer_id)
	if me == null:
		return false
	for id: int in Session.players:
		if id == peer_id:
			continue
		var other := Game.get_player_node(id)
		if other and other.global_position.distance_to(me.global_position) < radius:
			return false
	return true


# -------------------------------------------------------- presentation ----

@rpc("authority", "call_local", "reliable")
func _rpc_present(event_id: String, seed_value: int) -> void:
	_present(event_id, seed_value)


func _present(event_id: String, seed_value: int) -> void:
	AutoTest.record_horror_event(event_id)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	match event_id:
		"streetlights_wake":
			_present_streetlights_wake()
		"whisper_name":
			Audio.play_2d("res://assets/audio/voice/vo_whisper_placeholder.wav", -9.0, &"Voice")
			_caption("(a whisper, close to your ear)  “…%s…”" % Session.get_player_name(multiplayer.get_unique_id()), 3.0)
		"peripheral_figure":
			_present_peripheral_figure()
		"distant_knock":
			var me := Game.get_local_player()
			var origin := me.global_position if me else Vector3.ZERO
			var angle := rng.randf() * TAU
			var pos := origin + Vector3(cos(angle), 0.0, sin(angle)) * rng.randf_range(14.0, 22.0)
			Audio.play_at("res://assets/audio/sfx/sfx_distant_knock.wav", pos, -4.0)
			_caption("(three knocks, somewhere in the street)", 2.5)


func _present_streetlights_wake() -> void:
	for l in streetlights:
		l.flicker(1.2, false)
	Audio.fade_bus("Ambience", -60.0, 0.8) # THE SILENCE: the world stops making sound
	var tree := get_tree()
	await tree.create_timer(4.5).timeout
	if field_office_door:
		Audio.play_at("res://assets/audio/sfx/sfx_door_slam.wav", field_office_door.global_position, 4.0)
		_caption("(a door slams behind you)", 2.5)
	await tree.create_timer(1.6).timeout
	Audio.fade_bus("Ambience", 0.0, 3.0)


func _present_peripheral_figure() -> void:
	var watcher := PeripheralWatcher.new()
	watcher.spot = field_office_window_outside
	get_parent().add_child(watcher)


func _caption(text: String, seconds: float) -> void:
	var me := Game.get_local_player()
	if me and me.hud:
		me.hud.show_caption(text, seconds)


## Waits until the figure sits in the local player's PERIPHERAL vision
## (not dead centre), shows it for a fraction of a second, then removes it.
## If the moment never comes, the event silently expires: no forced scare.
class PeripheralWatcher extends Node3D:
	var spot := Vector3.ZERO
	var _life := 15.0
	var _shown := -1.0
	var _figure: Node3D

	func _ready() -> void:
		global_position = spot
		_figure = Node3D.new()
		var dark := Greybox.mat(Color(0.015, 0.015, 0.018), 1.0)
		var torso := MeshInstance3D.new()
		var cm := CapsuleMesh.new()
		cm.radius = 0.22
		cm.height = 2.2
		torso.mesh = cm
		torso.material_override = dark
		torso.position = Vector3(0, 1.25, 0)
		torso.rotation_degrees = Vector3(14, 0, 0) # hunched
		_figure.add_child(torso)
		var head := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.16
		sm.height = 0.36
		head.mesh = sm
		head.material_override = dark
		head.position = Vector3(0.24, 2.25, -0.25) # cocked hard to one side: listening
		_figure.add_child(head)
		_figure.visible = false
		add_child(_figure)

	func _process(delta: float) -> void:
		_life -= delta
		if _life <= 0.0:
			queue_free()
			return
		var me := Game.get_local_player()
		if me == null:
			return
		if _shown >= 0.0:
			_shown += delta
			if _shown > 0.35:
				queue_free()
			return
		var cam: Camera3D = me.camera
		var to := (global_position + Vector3.UP * 1.6) - cam.global_position
		var ang := rad_to_deg(acos(clampf((-cam.global_transform.basis.z).dot(to.normalized()), -1, 1)))
		if ang > 30.0 and ang < 70.0 and to.length() < 25.0:
			_figure.visible = true
			_shown = 0.0
