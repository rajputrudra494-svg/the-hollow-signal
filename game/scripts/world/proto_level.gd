extends Node3D
## PROTOTYPE LEVEL — "Main Street, Vesper" greybox.
##
## A 44 m stretch of street at night: road, sidewalks, building blocks, an
## abandoned car, streetlights, and one enterable building (the Field
## Office) with a door, light switch, radio and a letter. Exists to prove
## movement, interaction, shared state and one directed horror beat in
## solo AND multiplayer. All geometry is greybox to be replaced by
## modular Blender assets.

const PLAYER_SCENE := preload("res://scenes/player/player.tscn")

@onready var players_root: Node3D = $Players
@onready var director: HorrorDirector = $HorrorDirector

var _spawn_points: Array[Vector3] = []


func _ready() -> void:
	var intro: Camera3D = $IntroCamera
	intro.position = Vector3(-20.0, 2.0, 0.5)
	intro.look_at_from_position(intro.position, Vector3(10.0, 2.5, 0.0))
	_build_environment()
	_build_street()
	_build_field_office()
	_build_triggers()
	var wind := AudioStreamPlayer.new()
	wind.stream = Audio.looped("res://assets/audio/ambience/amb_wind_loop.wav")
	wind.bus = &"Ambience"
	wind.volume_db = -8.0
	wind.autoplay = true
	add_child(wind)
	for i in GameConfig.MAX_PLAYERS:
		_spawn_points.append(Vector3(-18.0, 0.2, -1.5 + i * 0.75))
	if multiplayer.is_server():
		Session.player_added.connect(_spawn_player)
		Session.player_removed.connect(_despawn_player)
		for id: int in Session.players:
			_spawn_player(id)
	Game.notify_level_ready(self)


func _exit_tree() -> void:
	if Session.player_added.is_connected(_spawn_player):
		Session.player_added.disconnect(_spawn_player)
		Session.player_removed.disconnect(_despawn_player)


# --------------------------------------------------------- spawning ----

func _spawn_player(peer_id: int) -> void:
	if players_root.has_node(str(peer_id)):
		return
	var p := PLAYER_SCENE.instantiate()
	p.name = str(peer_id)
	var info := Session.get_spawn_info(peer_id)
	var pos: Vector3 = info.position if info.restored else _spawn_points[Session.get_player_slot(peer_id) % _spawn_points.size()]
	var yaw: float = info.yaw if info.restored else -PI / 2.0
	p.position = pos
	p.rotation.y = yaw
	p.sync_pos = pos
	p.sync_yaw = yaw
	players_root.add_child(p, true)
	if info.restored:
		print("[Level] restored seat for peer %d at %s" % [peer_id, pos])


func _despawn_player(peer_id: int) -> void:
	var p := players_root.get_node_or_null(str(peer_id))
	if p:
		p.queue_free()


# -------------------------------------------------------- environment ----

func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.018, 0.021, 0.027)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.30, 0.34, 0.42)
	env.ambient_light_energy = 0.12
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.1
	env.fog_enabled = true
	env.fog_light_color = Color(0.11, 0.12, 0.14)
	env.fog_density = 0.045
	env.fog_sky_affect = 1.0
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_bloom = 0.02
	env.adjustment_enabled = true
	env.adjustment_saturation = 0.78
	env.adjustment_contrast = 1.06
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var moon := DirectionalLight3D.new()
	moon.light_color = Color(0.55, 0.62, 0.78)
	moon.light_energy = 0.12
	moon.rotation_degrees = Vector3(-38, 30, 0)
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 40.0
	add_child(moon)
	# Quality preset + brightness calibration (local presentation only).
	var profile := EnvironmentProfile.new()
	profile.world_environment = we
	profile.sun = moon
	profile.base_exposure = 1.1
	add_child(profile)


func _build_street() -> void:
	var geo := Node3D.new()
	geo.name = "Greybox"
	add_child(geo)
	var asphalt := Greybox.mat(Color(0.075, 0.075, 0.08), 0.95)
	var kerb := Greybox.mat(Color(0.32, 0.31, 0.29), 0.95)
	var brick := Greybox.mat(Color(0.27, 0.17, 0.14), 0.9)
	var plaster := Greybox.mat(Color(0.42, 0.40, 0.36), 0.95)
	var dark_glass := Greybox.mat(Color(0.03, 0.035, 0.04), 0.15, 0.2)
	var metal := Greybox.mat(Color(0.18, 0.19, 0.2), 0.5, 0.7)

	Greybox.box(geo, Vector3(48, 0.2, 7), Vector3(0, -0.1, 0), asphalt)
	Greybox.box(geo, Vector3(48, 0.35, 2.6), Vector3(0, -0.025, 4.8), kerb)
	Greybox.box(geo, Vector3(48, 0.35, 2.6), Vector3(0, -0.025, -4.8), kerb)
	# Lane markings, faded
	for i in range(-11, 12):
		Greybox.box(geo, Vector3(1.4, 0.005, 0.12), Vector3(i * 2.0, 0.003, 0), Greybox.mat(Color(0.5, 0.47, 0.38), 0.9), false)

	# North side blocks (field office is built separately at x -12..-4)
	Greybox.box(geo, Vector3(9, 7.5, 9), Vector3(-17.5, 3.75, -10.6), brick)
	Greybox.box(geo, Vector3(11, 5.2, 9), Vector3(1.5, 2.6, -10.6), plaster)   # the diner
	Greybox.box(geo, Vector3(7.5, 0.06, 2.2), Vector3(1.5, 0.9, -6.08), dark_glass, false)
	Greybox.box(geo, Vector3(12, 9.0, 9), Vector3(14.5, 4.5, -10.6), brick)
	# South side blocks
	Greybox.box(geo, Vector3(14, 6.5, 9), Vector3(-15, 3.25, 10.6), plaster)
	Greybox.box(geo, Vector3(10, 4.2, 9), Vector3(-1, 2.1, 10.6), brick)
	Greybox.box(geo, Vector3(16, 8.0, 9), Vector3(14, 4.0, 10.6), plaster)
	for x in [-19.0, -11.0, -3.0, 3.0, 9.0, 17.0]:
		Greybox.box(geo, Vector3(1.4, 1.5, 0.06), Vector3(x, 3.2, 6.08), dark_glass, false)
	# Street ends: a collapsed barrier west, a fallen tree east (block the
	# player softly; fog hides the world edge)
	Greybox.box(geo, Vector3(0.6, 1.2, 14), Vector3(-23.5, 0.6, 0), metal)
	var trunk := Greybox.cylinder(geo, 0.45, 15.0, Vector3(23.0, 0.45, 0), Greybox.mat(Color(0.16, 0.12, 0.09)))
	trunk.rotation_degrees = Vector3(90, 8, 0)
	Greybox.box(geo, Vector3(0.4, 4, 14), Vector3(24.2, 2, 0), Greybox.mat(Color(0, 0, 0, 0)), true).visible = false

	# Abandoned car
	var car := Node3D.new()
	car.position = Vector3(6.5, 0, 2.0)
	car.rotation_degrees.y = 8
	geo.add_child(car)
	var paint := Greybox.mat(Color(0.20, 0.25, 0.22), 0.55, 0.4)
	Greybox.box(car, Vector3(4.3, 0.75, 1.75), Vector3(0, 0.62, 0), paint)
	Greybox.box(car, Vector3(2.3, 0.6, 1.6), Vector3(-0.3, 1.27, 0), dark_glass)
	for wx in [-1.4, 1.4]:
		for wz in [-0.85, 0.85]:
			var w := Greybox.cylinder(car, 0.33, 0.22, Vector3(wx, 0.33, wz), Greybox.mat(Color(0.05, 0.05, 0.05)), false)
			w.rotation_degrees.x = 90

	# Streetlights: all dark at the start, except the far one at the east
	# end, which is the first thing that draws the eye down the street.
	var lamp_specs := [
		["light/street_01", Vector3(-14, 0, 5.3), false],
		["light/street_02", Vector3(-2, 0, 5.3), false],
		["light/street_03", Vector3(10, 0, 5.3), false],
		["light/street_04", Vector3(4, 0, -5.3), false],
		["light/street_05", Vector3(18, 0, -5.3), true],
	]
	for spec in lamp_specs:
		var l := _streetlight(geo, spec[0], spec[1], metal)
		director.streetlights.append(l)
		if multiplayer.is_server() and spec[2] and not WorldState.has(spec[0]):
			WorldState.server_set(spec[0], true)
	# The lamp right outside the field office: off until the Director's beat.
	director.office_lamp_outside = _streetlight(geo, "light/street_office", Vector3(-9.5, 0, -5.3), metal)


func _streetlight(parent: Node3D, key: String, base: Vector3, metal: Material) -> WorldLight:
	Greybox.cylinder(parent, 0.08, 6.2, base + Vector3(0, 3.1, 0), metal)
	var arm_dir := -signf(base.z)
	Greybox.box(parent, Vector3(0.1, 0.1, 1.4), base + Vector3(0, 6.1, arm_dir * 0.7), metal, false)
	var l := WorldLight.new()
	l.state_key = key
	l.position = base + Vector3(0, 5.95, arm_dir * 1.3)
	l.energy = 5.0
	l.light_range = 13.0
	l.light_color = Color(1.0, 0.66, 0.34) # sodium vapour
	parent.add_child(l)
	return l


# -------------------------------------------------------- field office ----

func _build_field_office() -> void:
	var fo := Node3D.new()
	fo.name = "FieldOffice"
	add_child(fo)
	var wallpaper := Greybox.mat(Color(0.36, 0.38, 0.33), 0.95)
	var floor_mat := Greybox.mat(Color(0.22, 0.17, 0.12), 0.85)
	var ceiling := Greybox.mat(Color(0.5, 0.49, 0.46), 0.95)
	var outer := Greybox.mat(Color(0.33, 0.30, 0.26), 0.95)
	var wood := Greybox.mat(Color(0.28, 0.2, 0.13), 0.75)
	var h := 3.2
	# Room spans x -12..-4, z -14..-6. Front wall (z = -6) has door + window.
	Greybox.box(fo, Vector3(8, 0.1, 8), Vector3(-8, 0.05, -10), floor_mat)
	Greybox.box(fo, Vector3(8.4, 0.2, 8.4), Vector3(-8, h + 0.1, -10), ceiling)
	Greybox.box(fo, Vector3(8.4, 3.0, 8.4), Vector3(-8, h + 1.7, -10), outer)  # upper storey mass
	Greybox.wall(fo, Vector3(-12.1, 0, -6.0), 8.2, h, 0.2, true, outer, [[3.5, 1.15, 2.2, h], [6.0, 1.3, 1.0, 2.1]])
	Greybox.wall(fo, Vector3(-12.1, 0, -14.0), 8.2, h, 0.2, true, wallpaper)
	Greybox.wall(fo, Vector3(-12.0, 0, -14.0), 8.0, h, 0.2, false, wallpaper)
	Greybox.wall(fo, Vector3(-4.0, 0, -14.0), 8.0, h, 0.2, false, wallpaper)
	# Sign above the door
	Greybox.box(fo, Vector3(2.6, 0.45, 0.05), Vector3(-8.0, 2.75, -5.86), Greybox.mat(Color(0.14, 0.16, 0.14)), false)

	# Door (hinge at the left edge of the opening)
	var hinge := Node3D.new()
	hinge.position = Vector3(-8.6, 0.0, -6.0)
	fo.add_child(hinge)
	var door := Door.new()
	door.interact_id = &"field_office"
	door.size = Vector3(1.15, 2.18, 0.06)
	hinge.add_child(door)
	director.field_office_door = door

	# Furniture
	Greybox.box(fo, Vector3(1.8, 0.06, 0.9), Vector3(-6.2, 0.76, -12.8), wood)          # desk top
	for lx in [-7.0, -5.4]:
		Greybox.box(fo, Vector3(0.06, 0.74, 0.8), Vector3(lx, 0.37, -12.8), wood)
	Greybox.box(fo, Vector3(0.5, 2.0, 1.6), Vector3(-11.6, 1.0, -9.0), Greybox.mat(Color(0.25, 0.27, 0.26), 0.6, 0.5)) # filing cabinets
	Greybox.box(fo, Vector3(2.4, 1.3, 0.04), Vector3(-9.5, 1.65, -13.86), Greybox.mat(Color(0.45, 0.36, 0.25)), false)  # evidence board
	for i in 7:
		Greybox.box(fo, Vector3(0.2, 0.26, 0.01), Vector3(-10.5 + i * 0.32, 1.5 + (i % 3) * 0.25, -13.83), Greybox.mat(Color(0.8, 0.77, 0.68)), false)

	# Interactables
	var radio := RadioSet.new()
	radio.interact_id = &"field_radio"
	radio.position = Vector3(-6.6, 0.79, -12.75)
	fo.add_child(radio)

	var letter := EvidencePickup.new()
	letter.interact_id = &"letter_field_office"
	letter.evidence_id = "letter_field_office"
	letter.title = "Unsent letter, Vesper Post Office stamp"
	letter.body = "Postmarked 14 Nov 1987. Addressed to “the investigators”. One line: «Don't let the radio count you.»"
	letter.category = "contradiction"
	letter.position = Vector3(-5.7, 0.795, -12.7)
	letter.rotation_degrees.y = 12
	fo.add_child(letter)

	var poster := EvidencePickup.new()
	poster.interact_id = &"missing_poster"
	poster.evidence_id = "missing_poster"
	poster.title = "MISSING poster on a streetlight"
	poster.body = "“Have you heard Elsie Hale?” — not seen. Heard. The date is after the official evacuation."
	poster.category = "observation"
	poster.size = Vector3(0.3, 0.42, 0.01)
	poster.position = Vector3(-2.0, 1.6, 5.2)
	add_child(poster)

	var lamp := WorldLight.new()
	lamp.state_key = "light/field_office"
	lamp.spot = false
	lamp.energy = 1.6
	lamp.light_range = 7.0
	lamp.light_color = Color(1.0, 0.82, 0.6)
	lamp.cast_shadows = true
	lamp.position = Vector3(-8.0, 2.9, -10.0)
	fo.add_child(lamp)

	var sw := LightSwitch.new()
	sw.interact_id = &"field_office_switch"
	sw.light_key = "light/field_office"
	sw.position = Vector3(-9.15, 1.35, -6.12)
	fo.add_child(sw)

	director.field_office_window_outside = Vector3(-5.3, 0.0, -2.2)


func _build_triggers() -> void:
	_zone("street_east", Vector3(17.5, 1.5, 0), Vector3(9, 3, 12))
	_zone("field_office", Vector3(-8, 1.5, -10), Vector3(7.6, 3, 7.6))


func _zone(zone_name: String, center: Vector3, size: Vector3) -> void:
	var a := Area3D.new()
	a.name = "Zone_" + zone_name
	a.collision_layer = 0
	a.collision_mask = 2
	a.monitorable = false
	a.position = center
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	a.add_child(cs)
	add_child(a)
	# Triggers are evaluated on the host only: one authority, no doubles.
	a.body_entered.connect(func(body: Node3D) -> void:
		if multiplayer.is_server() and body is InvestigatorPlayer:
			director.on_zone_entered(zone_name, body.peer_id))
