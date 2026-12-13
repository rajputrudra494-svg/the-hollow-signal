class_name InvestigatorPlayer
extends CharacterBody3D
## First-person investigator. One scene for every peer.
##
## Movement is CLIENT-AUTHORITATIVE: each peer simulates its own body and
## replicates sync_* at ~30 Hz; everyone else interpolates. This is the
## standard co-op model (instant, lag-free controls) — the host still owns
## everything that matters (doors, evidence, puzzles, horror), and does a
## cheap plausibility check on movement. Node name == owning peer id.

const WALK_SPEED := 2.4
const SPRINT_SPEED := 4.4
const CROUCH_SPEED := 1.3
const ACCEL := 10.0
const STAND_HEAD := 1.62
const CROUCH_HEAD := 1.05

@export var sync_pos := Vector3.ZERO
@export var sync_yaw := 0.0
@export var sync_pitch := 0.0
@export var sync_speed := 0.0
@export var sync_flashlight := true
@export var sync_crouch := false
## True while the player is in a menu/puzzle UI: the Horror Director holds
## targeted scares instead of hitting someone who can't react.
@export var sync_busy := false
## False until the owning peer has been placed at its host-chosen spawn.
## Until then, everyone ignores this body's sync_pos (it would be 0,0,0).
@export var sync_placed := false

var peer_id := 1
var is_local := false
var hud: Node = null
var _pitch := 0.0
var _stride := 0.0
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)
var _last_check_pos := Vector3.ZERO
var _last_check_time := 0.0
var _spawn_pos := Vector3.ZERO # host-side record of where this body spawned
var _spawn_yaw := 0.0

@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera
@onready var flashlight: SpotLight3D = $Head/Camera/Flashlight
@onready var ray: RayCast3D = $Head/Camera/InteractRay
@onready var body_mesh: MeshInstance3D = $Body
@onready var name_label: Label3D = $NameLabel
@onready var footsteps: AudioStreamPlayer3D = $Footsteps


func _enter_tree() -> void:
	peer_id = name.to_int()
	set_multiplayer_authority(peer_id)


func _ready() -> void:
	add_to_group("players")
	is_local = is_multiplayer_authority()
	footsteps.stream = load("res://assets/audio/sfx/sfx_footstep.wav")
	if multiplayer.is_server():
		_spawn_pos = sync_pos
		_spawn_yaw = sync_yaw
	if sync_pos != Vector3.ZERO:
		global_position = sync_pos
	rotation.y = sync_yaw
	Session.players_changed.connect(_refresh_identity)
	_refresh_identity()
	if is_local:
		camera.current = true
		camera.fov = Settings.fov
		Settings.changed.connect(func() -> void: camera.fov = Settings.fov)
		body_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		$Head/Visor.visible = false
		name_label.visible = false
		footsteps.volume_db = -10.0
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		hud = preload("res://scripts/ui/hud.gd").new()
		hud.player = self
		add_child(hud)
		sync_pos = global_position
		sync_yaw = rotation.y
		if multiplayer.is_server():
			sync_placed = true
		else:
			# A synchronizer ignores incoming state for nodes this peer owns,
			# so the host's spawn position never reaches us through it. Ask.
			_rpc_request_placement.rpc_id(1)
	else:
		camera.current = false
		# Other players' flashlights: visible beam, no shadows (performance:
		# six shadowed spotlights is too much for integrated GPUs).
		flashlight.shadow_enabled = false
		flashlight.spot_range = 16.0
		ray.enabled = false
	flashlight.visible = sync_flashlight


func _refresh_identity() -> void:
	var slot := Session.get_player_slot(peer_id)
	name_label.text = Session.get_player_name(peer_id)
	var m := StandardMaterial3D.new()
	m.albedo_color = GameConfig.SLOT_COLORS[slot % GameConfig.SLOT_COLORS.size()]
	m.roughness = 0.85
	body_mesh.material_override = m


func _unhandled_input(event: InputEvent) -> void:
	if not is_local or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	if event is InputEventMouseMotion:
		rotate_y(-event.relative.x * Settings.mouse_sensitivity)
		_pitch = clampf(_pitch - event.relative.y * Settings.mouse_sensitivity, deg_to_rad(-85), deg_to_rad(85))
		head.rotation.x = _pitch
	elif event.is_action_pressed(&"flashlight"):
		sync_flashlight = not sync_flashlight
		flashlight.visible = sync_flashlight
		Audio.play_at("res://assets/audio/sfx/sfx_relay_click.wav", camera.global_position, -16.0)
	elif event.is_action_pressed(&"interact"):
		var target := _look_target()
		if target:
			WorldState.request_interact(String(target.interact_id))


func _physics_process(delta: float) -> void:
	if is_local:
		_local_move(delta)
	else:
		_remote_follow(delta)
	_footstep_tick(delta)
	if multiplayer.is_server() and not is_local:
		_host_plausibility_check()


func _local_move(delta: float) -> void:
	if not sync_placed:
		return
	var input_enabled := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	var dir := Vector2.ZERO
	var crouch := false
	var sprint := false
	if input_enabled:
		dir = Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
		crouch = Input.is_action_pressed(&"crouch")
		sprint = Input.is_action_pressed(&"sprint") and not crouch and dir.y < 0.0
	var speed := CROUCH_SPEED if crouch else (SPRINT_SPEED if sprint else WALK_SPEED)
	var wish := (transform.basis * Vector3(dir.x, 0, dir.y)).normalized() * speed
	velocity.x = lerpf(velocity.x, wish.x, clampf(ACCEL * delta, 0, 1))
	velocity.z = lerpf(velocity.z, wish.z, clampf(ACCEL * delta, 0, 1))
	if not is_on_floor():
		velocity.y -= _gravity * delta
	else:
		velocity.y = maxf(velocity.y, -0.1)
	move_and_slide()
	head.position.y = lerpf(head.position.y, CROUCH_HEAD if crouch else STAND_HEAD, clampf(10 * delta, 0, 1))
	sync_pos = global_position
	sync_yaw = rotation.y
	sync_pitch = _pitch
	sync_crouch = crouch
	sync_speed = Vector2(velocity.x, velocity.z).length()
	if hud:
		var target := _look_target()
		hud.set_prompt(target.get_prompt() if target else "")


func _remote_follow(delta: float) -> void:
	if not sync_placed:
		return
	if global_position.distance_to(sync_pos) > 6.0:
		global_position = sync_pos # teleport / respawn
	else:
		global_position = global_position.lerp(sync_pos, 1.0 - exp(-14.0 * delta))
	rotation.y = lerp_angle(rotation.y, sync_yaw, 1.0 - exp(-14.0 * delta))
	head.rotation.x = lerp_angle(head.rotation.x, sync_pitch, 1.0 - exp(-14.0 * delta))
	head.position.y = lerpf(head.position.y, CROUCH_HEAD if sync_crouch else STAND_HEAD, clampf(10 * delta, 0, 1))
	flashlight.visible = sync_flashlight


func _footstep_tick(delta: float) -> void:
	var speed := sync_speed
	if speed < 0.4:
		_stride = 0.0
		return
	_stride += speed * delta
	var stride_len := 0.75 if speed < 3.0 else 1.05
	if _stride >= stride_len:
		_stride = 0.0
		footsteps.pitch_scale = randf_range(0.85, 1.12)
		footsteps.volume_db = (-10.0 if is_local else 0.0) + (-8.0 if sync_crouch else 0.0)
		footsteps.play()


func _look_target() -> Interactable:
	if not ray.is_colliding():
		return null
	return ray.get_collider() as Interactable


## Host-side sanity check of client-reported movement. Co-op sessions are
## private, so this logs rather than punishes; it exists so the hook is in
## place if public sessions are ever added.
func _host_plausibility_check() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now - _last_check_time < 1.0:
		return
	var moved := sync_pos.distance_to(_last_check_pos)
	if _last_check_time > 0.0 and moved > SPRINT_SPEED * (now - _last_check_time) * 2.5 + 7.0:
		print("[Host] peer %d moved %.1fm in %.1fs (teleport or desync)" % [peer_id, moved, now - _last_check_time])
	_last_check_pos = sync_pos
	_last_check_time = now


@rpc("any_peer", "call_remote", "reliable")
func _rpc_request_placement() -> void:
	if multiplayer.is_server() and multiplayer.get_remote_sender_id() == peer_id:
		_rpc_place.rpc_id(peer_id, _spawn_pos, _spawn_yaw)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_place(pos: Vector3, yaw: float) -> void:
	if multiplayer.get_remote_sender_id() != 1 or not is_local:
		return
	teleport_to(pos, yaw)
	sync_placed = true


# ------------------------------------------- local presentation hooks ----

func on_evidence_found(entry: Dictionary) -> void:
	if hud:
		hud.toast("Evidence logged: %s  (found by %s)" % [entry.title, entry.found_by])


func set_busy(busy: bool) -> void:
	sync_busy = busy


func teleport_to(pos: Vector3, yaw := 0.0) -> void:
	global_position = pos
	rotation.y = yaw
	sync_pos = pos
	sync_yaw = yaw
	velocity = Vector3.ZERO
