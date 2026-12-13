extends Node3D
## VS-0 look-development viewer for the beauty corner (not a gameplay level).
##
## Controls: click to capture mouse · WASD/QE move · Shift fast · Tab next
## viewpoint · 1/2/3 Low/Medium/High · F9 the Silence · F10 dry/wet ·
## F11 screenshot (user://screens) · H help · Esc back to the menu.
##
## Automated capture (used for milestone gates):
##   Godot --path game res://scenes/lookdev/beauty_corner.tscn -- --lookdev-shots=<dir>
## renders every viewpoint at every preset (+ Silence and dry variants),
## saves PNGs and a CSV of GPU frame times, then quits.

const VIEWPOINTS := [
	["Hero: the corner from across Main Street", Vector3(-9.5, 1.65, 12.5), Vector3(-3.5, 3.2, -3.0)],
	["Shopfront, looking west", Vector3(10.5, 1.65, 1.9), Vector3(-6.0, 2.6, 1.0)],
	["Side street, looking south", Vector3(-6.6, 1.65, -15.0), Vector3(-3.0, 2.4, 6.0)],
	["Into the shop window", Vector3(1.9, 1.62, 2.4), Vector3(1.6, 1.25, -3.0)],
	["Wide, from above", Vector3(-15.0, 7.5, 21.0), Vector3(0.0, 3.0, -2.0)],
]
const MORSE_HEAR := ".... . .- .-."
const SPEED := 3.0

@onready var _cam: Camera3D = $Camera
@onready var _weather: VesperWeather = $Weather
@onready var _beacon: MeshInstance3D = $Beacon
@onready var _env: WorldEnvironment = $WorldEnvironment

var _view := 0
var _yaw := 0.0
var _pitch := 0.0
var _help: Label
var _shots_dir := ""
var _beacon_seq: Array[float] = []   # alternating on/off durations
var _beacon_t := 0.0
var _beacon_i := 0


func _ready() -> void:
	_build_extras()
	_build_beacon_sequence()
	_build_help()
	_set_view(0)
	for a in OS.get_cmdline_user_args() + OS.get_cmdline_args():
		if a.begins_with("--lookdev-shots"):
			_shots_dir = a.get_slice("=", 1) if "=" in a else ProjectSettings.globalize_path("user://screens/lookdev")
	if _shots_dir != "":
		_capture_all.call_deferred()


# ---------------------------------------------------------------------------
# Scene extras built at runtime (wires, weeds, sign, mist)
# ---------------------------------------------------------------------------
func _anchor(root: String, anchor: String) -> Vector3:
	var n := get_node(root).find_child(anchor, true, false) as Node3D
	return n.global_position if n else get_node(root).global_position


func _build_extras() -> void:
	var wires := Node3D.new()
	wires.name = "Wires"
	add_child(wires)
	# Power lines: pole to pole across Main Street and up the side street.
	for w in ["wire_a", "wire_b", "wire_c", "wire_d"]:
		SagWire.create(wires, _anchor("PoleSouth", w), _anchor("PoleWest", w), 0.55)
		SagWire.create(wires, _anchor("PoleWest", w), _anchor("PoleNorth", w), 0.75)
		SagWire.create(wires, _anchor("PoleSouth", w), _anchor("PoleSouth", w) + Vector3(0, 0.3, 30), 0.9)
	# Telephone/PA lines: pole -> building bracket, horn pole -> building.
	SagWire.create(wires, _anchor("PoleWest", "wire_low"), _anchor("CornerBuilding", "wire_bracket"), 0.5, 0.014)
	SagWire.create(wires, _anchor("HornPole", "sound_anchor"), _anchor("CornerBuilding", "wire_bracket"), 0.35, 0.014)
	SagWire.create(wires, _anchor("HornPole", "sound_anchor"), _anchor("PoleWest", "wire_low"), 0.6, 0.014)
	SagWire.create(wires, _anchor("ClapboardHouse", "SM_vs0_clapboard_house") + Vector3(-13.2, 6.6, -2.0), _anchor("PoleWest", "wire_low"), 0.4, 0.012)

	# Shop sign (painted lettering on the fascia board).
	var sign := Label3D.new()
	sign.text = "HALVORSEN & SON  ·  HARDWARE"
	sign.font_size = 64
	sign.pixel_size = 0.0042
	sign.modulate = Color(0.8, 0.74, 0.58, 0.92)
	sign.outline_size = 0
	sign.shaded = true
	sign.double_sided = false
	sign.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	add_child(sign)
	sign.global_position = _anchor("CornerBuilding", "sign_anchor") + Vector3(0, 0, 0.004)

	# Weeds: gutters, wall bases, the house's front strip.
	var weeds := WeedScatter.new()
	weeds.name = "Weeds"
	weeds.segments = PackedVector3Array([
		Vector3(-1.0, 0.0, 3.1), Vector3(44.0, 0.0, 3.1),          # north gutter
		Vector3(-44.0, 0.0, 10.42), Vector3(44.0, 0.0, 10.42),      # south gutter
		Vector3(-3.1, 0.0, -1.0), Vector3(-3.1, 0.0, -34.0),        # side street east gutter
		Vector3(-10.42, 0.0, -1.0), Vector3(-10.42, 0.0, -34.0),    # side street west gutter
		Vector3(5.7, 0.15, 0.13), Vector3(19.4, 0.15, 0.13),        # building base
		Vector3(-0.13, 0.15, -0.6), Vector3(-0.13, 0.15, -9.0),
		Vector3(-21.0, 0.15, -0.55), Vector3(-15.4, 0.15, -0.55),   # house front strip
		Vector3(-14.0, 0.15, -0.55), Vector3(-13.0, 0.15, -0.55),
		Vector3(-12.9, 0.15, -1.0), Vector3(-12.9, 0.15, -10.0),
	])
	weeds.per_metre = 4.0
	add_child(weeds)
	var yard := WeedScatter.new()
	yard.name = "YardGrass"
	yard.segments = PackedVector3Array([Vector3(-20.8, 0.15, -0.5), Vector3(-15.5, 0.15, -0.5)])
	yard.per_metre = 14.0
	yard.spread = 0.4
	yard.size_range = Vector2(0.6, 1.2)
	yard.random_seed = 3
	add_child(yard)

	# Mist cards (kept on every preset; thinner where volumetric fog exists).
	var cards := Node3D.new()
	cards.name = "MistCards"
	add_child(cards)
	for spec in [
		[Vector3(-30, 1.6, 7.0), Vector2(16, 5)], [Vector3(34, 1.6, 7.0), Vector2(18, 5)],
		[Vector3(-7.0, 1.4, -26.0), Vector2(12, 4)], [Vector3(14, 1.1, 8.0), Vector2(10, 3)],
		[Vector3(-14, 1.0, 5.0), Vector2(9, 3)], [Vector3(-6.5, 2.4, -9.0), Vector2(8, 4)],
		[Vector3(8.0, 4.5, 6.0), Vector2(9, 5)],
	]:
		var mi := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = spec[1]
		mi.mesh = q
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://shaders/fog_card.gdshader")
		mat.set_shader_parameter(&"noise_tex", preload("res://assets/textures/vs0/fog_noise.png"))
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		cards.add_child(mi)
		mi.position = spec[0]
	# The south lamp is dead: swap its glowing bowl for dark glass.
	var dead := StandardMaterial3D.new()
	dead.albedo_color = Color(0.12, 0.1, 0.08)
	dead.roughness = 0.3
	var lamp_mesh := $LampSouthBroken.find_child("SM_vs0_streetlamp_sodium", true, false) as MeshInstance3D
	if lamp_mesh:
		for i in lamp_mesh.mesh.get_surface_count():
			if lamp_mesh.mesh.surface_get_material(i).resource_name == "M_lamp_glass":
				lamp_mesh.set_surface_override_material(i, dead)


# ---------------------------------------------------------------------------
# Radio-mast beacon blinking "HEAR" in Morse (optional lore, visual plan 1.3)
# ---------------------------------------------------------------------------
func _build_beacon_sequence() -> void:
	var unit := 0.28
	for word_char in MORSE_HEAR.split(" "):
		for sym in word_char:
			_beacon_seq.append(unit * (3.0 if sym == "-" else 1.0))
			_beacon_seq.append(unit)
		_beacon_seq[-1] = unit * 3.0
	_beacon_seq[-1] = unit * 9.0


func _process(delta: float) -> void:
	if not _weather.silent:   # the beacon stops too when the world holds its breath
		_beacon_t += delta
		if _beacon_t >= _beacon_seq[_beacon_i]:
			_beacon_t = 0.0
			_beacon_i = (_beacon_i + 1) % _beacon_seq.size()
			_beacon.visible = _beacon_i % 2 == 0
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and _shots_dir == "":
		var dir := Vector3(
			Input.get_axis(&"move_left", &"move_right"),
			float(Input.is_physical_key_pressed(KEY_E)) - float(Input.is_physical_key_pressed(KEY_Q)),
			Input.get_axis(&"move_forward", &"move_back"))
		var speed := SPEED * (4.0 if Input.is_action_pressed(&"sprint") else 1.0)
		_cam.global_position += _cam.global_transform.basis * dir * speed * delta


# ---------------------------------------------------------------------------
# Viewer controls
# ---------------------------------------------------------------------------
func _set_view(i: int) -> void:
	_view = i % VIEWPOINTS.size()
	var v: Array = VIEWPOINTS[_view]
	_cam.global_position = v[1]
	_cam.look_at(v[2], Vector3.UP)
	_yaw = _cam.rotation.y
	_pitch = _cam.rotation.x
	_update_help()


func _unhandled_input(event: InputEvent) -> void:
	if _shots_dir != "":
		return
	if event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_yaw -= event.relative.x * Settings.mouse_sensitivity
		_pitch = clampf(_pitch - event.relative.y * Settings.mouse_sensitivity, -1.4, 1.4)
		_cam.rotation = Vector3(_pitch, _yaw, 0)
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_TAB: _set_view(_view + 1)
			KEY_1, KEY_2, KEY_3:
				Settings.quality = event.physical_keycode - KEY_1
				Settings.apply()
				_update_help()
			KEY_F9:
				_weather.set_silence(not _weather.silent)
				_update_help()
			KEY_F10:
				_weather.wetness = 0.0 if _weather.wetness > 0.5 else 0.85
				_weather.set_rain(_weather.wetness > 0.5)
				_update_help()
			KEY_F11: _screenshot(ProjectSettings.globalize_path("user://screens"), "lookdev_%d" % Time.get_unix_time_from_system())
			KEY_H: _help.visible = not _help.visible
			KEY_ESCAPE:
				if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
					Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
				else:
					Settings.save_settings()
					get_tree().change_scene_to_file(GameConfig.MAIN_MENU)


func _build_help() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_help = Label.new()
	_help.position = Vector2(16, 12)
	_help.add_theme_font_size_override("font_size", 13)
	_help.add_theme_color_override("font_color", Color(0.86, 0.82, 0.72))
	_help.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	layer.add_child(_help)


func _update_help() -> void:
	if _help == null:
		return
	_help.text = "VS-0 LOOK-DEV · %s\nPreset: %s · %s · %s\nclick: mouse look · WASD/QE move · Tab view · 1/2/3 preset · F9 Silence · F10 dry/wet · F11 screenshot · H hide · Esc menu" % [
		VIEWPOINTS[_view][0], Settings.QUALITY_NAMES[Settings.effective_quality()],
		"THE SILENCE" if _weather.silent else "ambient", "wet" if _weather.wetness > 0.5 else "dry"]


# ---------------------------------------------------------------------------
# Cost breakdown on the hero view at Low: switch one feature off at a time.
# ---------------------------------------------------------------------------
func _breakdown(rows: Array[String]) -> void:
	Settings.quality = 0
	Settings.apply()
	_set_view(0)
	var env := _env.environment
	var tests := [
		["all on", func(_on: bool) -> void: pass],
		["- rain", func(on: bool) -> void: _weather.set_rain(on)],
		["- mist cards", func(on: bool) -> void: $MistCards.visible = on],
		["- weeds", func(on: bool) -> void:
			$Weeds.visible = on
			$YardGrass.visible = on],
		["- lamp shadow", func(on: bool) -> void: $SodiumCorner.shadow_enabled = on],
		["- glow", func(on: bool) -> void: env.glow_enabled = on],
		["- reflection probe", func(on: bool) -> void: $ReflectionProbe.visible = on],
		["- depth fog", func(on: bool) -> void: env.fog_enabled = on],
		["- wires", func(on: bool) -> void: $Wires.visible = on],
		["- lights (2 spots, 2 omni)", func(on: bool) -> void:
			for n in ["SodiumCorner", "SodiumEast", "WindowLight", "ShopGlow"]:
				get_node(n).visible = on],
	]
	for t in tests:
		t[1].call(false)
		await get_tree().create_timer(0.6).timeout
		var m: Array = await _measure(2.0)
		t[1].call(true)
		rows.append("breakdown %s,Low,%.1f,%.2f,%d,%d,%.0f" % [t[0], m[0], m[1], m[2], m[3], m[4]])
		print("breakdown %-28s %5.1f fps  gpu %5.2f ms" % [t[0], m[0], m[1]])


# ---------------------------------------------------------------------------
# Automated capture
# ---------------------------------------------------------------------------
func _screenshot(dir: String, file_name: String) -> String:
	DirAccess.make_dir_recursive_absolute(dir)
	var path := dir.path_join(file_name + ".png")
	get_viewport().get_texture().get_image().save_png(path)
	return path


func _measure(seconds: float) -> Array:
	var rid := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	var gpu := 0.0
	var n := 0
	var f0 := Engine.get_frames_drawn()
	var t0 := Time.get_ticks_usec()
	while Time.get_ticks_usec() - t0 < seconds * 1_000_000:
		await get_tree().process_frame
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(rid)
		n += 1
	var fps := (Engine.get_frames_drawn() - f0) / ((Time.get_ticks_usec() - t0) / 1_000_000.0)
	return [fps, gpu / maxi(n, 1), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0]


func _capture_all() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	_help.visible = false
	var saved_quality := Settings.quality
	var rows: Array[String] = ["shot,preset,fps,gpu_ms,draw_calls,primitives,vram_mb"]
	await get_tree().create_timer(1.5).timeout
	for q in 3:
		Settings.quality = q
		Settings.apply()
		for i in VIEWPOINTS.size():
			_set_view(i)
			await get_tree().create_timer(0.8).timeout
			var m: Array = await _measure(1.5)
			_screenshot(_shots_dir, "v%d_%s" % [i, Settings.QUALITY_NAMES[q].to_lower()])
			rows.append("v%d,%s,%.1f,%.2f,%d,%d,%.0f" % [i, Settings.QUALITY_NAMES[q], m[0], m[1], m[2], m[3], m[4]])
			print("v%d %-6s %5.1f fps  gpu %5.2f ms  draws %4d  prims %7d  vram %4.0f MB  %s" % [i, Settings.QUALITY_NAMES[q], m[0], m[1], m[2], m[3], m[4], VIEWPOINTS[i][0]])
	# Variants on Low: the Silence (rain frozen mid-air) and a dry night.
	Settings.quality = 0
	Settings.apply()
	_set_view(0)
	await get_tree().create_timer(1.0).timeout
	_weather.set_silence(true)
	await get_tree().create_timer(0.6).timeout
	_screenshot(_shots_dir, "v0_low_silence")
	_weather.set_silence(false)
	_weather.wetness = 0.0
	_weather.set_rain(false)
	await get_tree().create_timer(1.5).timeout
	_screenshot(_shots_dir, "v0_low_dry")
	_weather.wetness = 0.85
	_weather.set_rain(true)
	await _breakdown(rows)
	var f := FileAccess.open(_shots_dir.path_join("lookdev_metrics.csv"), FileAccess.WRITE)
	f.store_string("\n".join(rows) + "\n")
	f.close()
	Settings.quality = saved_quality
	print("lookdev shots saved to ", _shots_dir)
	get_tree().quit(0)
