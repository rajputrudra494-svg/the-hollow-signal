extends CanvasLayer
## In-game HUD for the LOCAL player only: crosshair, prompt, captions,
## journal (team / evidence / session), pause menu. Deliberately minimal.

var player: Node = null

var _prompt: Label
var _caption: Label
var _toast: Label
var _status: Label
var _journal: PanelContainer
var _journal_body: RichTextLabel
var _session_box: VBoxContainer
var _code_label: Label
var _pause: PanelContainer
var _caption_timer := 0.0
var _toast_timer := 0.0
var _code_revealed := false

const INK := Color(0.86, 0.82, 0.72)
const DIM := Color(0.55, 0.53, 0.48)


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var dot := ColorRect.new()
	dot.color = Color(1, 1, 1, 0.55)
	dot.size = Vector2(3, 3)
	dot.set_anchors_preset(Control.PRESET_CENTER)
	dot.position = -dot.size / 2
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dot)

	_prompt = _label(root, 18, INK)
	_prompt.set_anchors_preset(Control.PRESET_CENTER)
	_prompt.position = Vector2(-300, 40)
	_prompt.size = Vector2(600, 30)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	_caption = _label(root, 22, Color(0.95, 0.93, 0.88))
	_caption.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_caption.position = Vector2(-450, -130)
	_caption.size = Vector2(900, 60)
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	_toast = _label(root, 16, INK)
	_toast.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_toast.position = Vector2(-620, 20)
	_toast.size = Vector2(600, 30)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	_status = _label(root, 13, DIM)
	_status.position = Vector2(16, 12)

	_build_journal(root)
	_build_pause(root)


func _label(parent: Control, font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 5)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _panel(parent: Control, w: float, h: float) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.045, 0.05, 0.94)
	sb.border_color = Color(0.36, 0.33, 0.27)
	sb.set_border_width_all(1)
	sb.set_content_margin_all(22)
	p.add_theme_stylebox_override("panel", sb)
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.custom_minimum_size = Vector2(w, h)
	p.position = Vector2(-w / 2, -h / 2)
	p.visible = false
	parent.add_child(p)
	return p


func _build_journal(root: Control) -> void:
	_journal = _panel(root, 760, 520)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	_journal.add_child(vb)
	var title := _label(vb, 20, INK)
	title.text = "FIELD JOURNAL"
	_journal_body = RichTextLabel.new()
	_journal_body.bbcode_enabled = true
	_journal_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_journal_body.add_theme_color_override("default_color", INK)
	vb.add_child(_journal_body)
	_session_box = VBoxContainer.new()
	vb.add_child(_session_box)
	_code_label = _label(_session_box, 15, INK)
	var row := HBoxContainer.new()
	_session_box.add_child(row)
	var reveal := Button.new()
	reveal.text = "Show / hide room code"
	reveal.pressed.connect(func() -> void:
		_code_revealed = not _code_revealed
		_refresh_journal())
	row.add_child(reveal)
	if Net.mode == Net.Mode.HOST:
		var upnp := Button.new()
		upnp.text = "Try automatic port opening (UPnP)"
		upnp.pressed.connect(_on_upnp_pressed)
		row.add_child(upnp)


func _build_pause(root: Control) -> void:
	_pause = _panel(root, 460, 500)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	_pause.add_child(vb)
	var t := _label(vb, 20, INK)
	t.text = "PAUSED" if Net.mode == Net.Mode.SOLO else "MENU  (the world keeps moving)"
	_slider(vb, "Mouse sensitivity", 0.0005, 0.008, Settings.mouse_sensitivity, func(v: float) -> void: Settings.mouse_sensitivity = v)
	_slider(vb, "Field of view", 60, 100, Settings.fov, func(v: float) -> void: Settings.fov = v)
	_slider(vb, "Master volume (dB)", -40, 6, Settings.master_volume_db, func(v: float) -> void: Settings.master_volume_db = v)
	_slider(vb, "Brightness", 0.5, 2.5, Settings.brightness, func(v: float) -> void: Settings.brightness = v)
	var quality := OptionButton.new()
	quality.add_item("Graphics: Auto (%s)" % Settings.QUALITY_NAMES[Settings.auto_quality()], 0)
	for i in Settings.QUALITY_NAMES.size():
		quality.add_item("Graphics: " + Settings.QUALITY_NAMES[i], i + 1)
	quality.select(Settings.quality + 1)
	quality.item_selected.connect(func(idx: int) -> void:
		Settings.quality = idx - 1
		Settings.apply())
	vb.add_child(quality)
	var flash := CheckBox.new()
	flash.text = "Reduce flashing lights"
	flash.button_pressed = Settings.reduce_flashing
	flash.toggled.connect(func(on: bool) -> void:
		Settings.reduce_flashing = on
		Settings.apply())
	vb.add_child(flash)
	var resume := Button.new()
	resume.text = "Resume"
	resume.pressed.connect(func() -> void: _set_pause(false))
	vb.add_child(resume)
	var leave := Button.new()
	leave.text = "End session" if Net.mode == Net.Mode.HOST else "Leave investigation"
	leave.pressed.connect(func() -> void:
		get_tree().paused = false
		Settings.save_settings()
		Net.leave(""))
	vb.add_child(leave)


func _slider(parent: Control, text: String, lo: float, hi: float, value: float, setter: Callable) -> void:
	var l := _label(parent, 14, DIM)
	l.text = text
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = (hi - lo) / 200.0
	s.value = value
	s.value_changed.connect(func(v: float) -> void:
		setter.call(v)
		Settings.apply())
	parent.add_child(s)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause"):
		if _journal.visible:
			_set_journal(false)
		else:
			_set_pause(not _pause.visible)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"journal") and not _pause.visible:
		_set_journal(not _journal.visible)
		get_viewport().set_input_as_handled()


func _set_journal(open: bool) -> void:
	_journal.visible = open
	if open:
		_refresh_journal()
	_update_mouse()


func _set_pause(open: bool) -> void:
	_pause.visible = open
	if Net.mode == Net.Mode.SOLO:
		get_tree().paused = open
	if not open:
		Settings.save_settings()
	_update_mouse()


func _update_mouse() -> void:
	var menu := _journal.visible or _pause.visible
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if menu else Input.MOUSE_MODE_CAPTURED
	if player:
		player.set_busy(menu)


func _process(delta: float) -> void:
	if _caption_timer > 0.0:
		_caption_timer -= delta
		if _caption_timer <= 0.0:
			_caption.text = ""
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			_toast.text = ""
	var mode_name: String = ["", "Solo", "Host", "Client"][Net.mode]
	var line := "%s  ·  %d/%d investigators  ·  %d fps" % [mode_name, Session.player_count(), Session.max_players, Engine.get_frames_per_second()]
	var rtt := Net.get_host_rtt_ms()
	if rtt >= 0:
		line += "  ·  %d ms" % rtt
	_status.text = line
	if _journal.visible and Engine.get_process_frames() % 30 == 0:
		_refresh_journal()


func set_prompt(text: String) -> void:
	_prompt.text = ("[E]  " + text) if text != "" else ""


func show_caption(text: String, seconds: float) -> void:
	if not Settings.captions:
		return
	_caption.text = text
	_caption_timer = seconds


func toast(text: String) -> void:
	_toast.text = text
	_toast_timer = 4.0


func _refresh_journal() -> void:
	var t := "[color=#8a857a]TEAM[/color]\n"
	var ids := Session.players.keys()
	ids.sort()
	for id: int in ids:
		var you := "  (you)" if id == multiplayer.get_unique_id() else ""
		t += "  · %s%s\n" % [Session.get_player_name(id), you]
	t += "\n[color=#8a857a]EVIDENCE — shared with the whole team[/color]\n"
	var keys := WorldState.keys_with_prefix("evidence/")
	if keys.is_empty():
		t += "  Nothing yet.\n"
	for k: String in keys:
		var e: Dictionary = WorldState.get_value(k)
		t += "  [b]%s[/b]  [color=#8a857a](%s · found by %s)[/color]\n     %s\n" % [e.title, e.category, e.found_by, e.body]
	_journal_body.text = t
	_session_box.visible = Net.is_online()
	if Net.mode == Net.Mode.HOST:
		if _code_revealed:
			var lines := "Port UDP %d\n" % Net.port
			for a in NetDiagnostics.lan_addresses():
				lines += "LAN %s   code %s\n" % [a, RoomCode.encode(a, Net.port)]
			if NetDiagnostics.external_address != "":
				lines += "Internet (UPnP) code %s\n" % RoomCode.encode(NetDiagnostics.external_address, Net.port)
			_code_label.text = lines + NetDiagnostics.last_report
		else:
			_code_label.text = "Room codes hidden (they contain your address in disguise; share privately)."
	else:
		_code_label.text = ""


func _on_upnp_pressed() -> void:
	_code_label.text = "Asking your router to open UDP %d…" % Net.port
	NetDiagnostics.open_port_async(Net.port, func() -> void:
		_code_revealed = true
		_refresh_journal())
