extends Control
## Main menu (prototype). Final direction: a dark van interior with a radio
## whose tuning dial selects menu entries — see the pre-production doc.

const INK := Color(0.86, 0.82, 0.72)
const DIM := Color(0.5, 0.48, 0.43)

var _status: Label
var _name: LineEdit
var _host_port: SpinBox
var _host_max: SpinBox
var _host_pass: LineEdit
var _join_addr: LineEdit
var _join_port: SpinBox
var _join_pass: LineEdit
var _diag: Label


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# First launch: brightness calibration before anything else (skipped by
	# automated tests, which never show UI).
	if not Settings.calibrated and not AutoTest.active:
		get_tree().change_scene_to_file.call_deferred(GameConfig.CALIBRATION)
		return
	var bg := ColorRect.new()
	bg.color = Color(0.025, 0.027, 0.03)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 64)
	add_child(margin)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 64)
	margin.add_child(cols)

	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 420
	left.add_theme_constant_override("separation", 14)
	cols.add_child(left)
	var title := _label(left, "THE HOLLOW SIGNAL", 34, INK)
	title.add_theme_constant_override("outline_size", 0)
	_label(left, "networking prototype  ·  v%s  ·  protocol %d" % [GameConfig.GAME_VERSION, GameConfig.PROTOCOL_VERSION], 13, DIM)
	_spacer(left, 18)
	_label(left, "Your name", 13, DIM)
	_name = LineEdit.new()
	_name.text = Settings.player_name
	_name.max_length = 20
	left.add_child(_name)
	_spacer(left, 8)
	_button(left, "Investigate alone", _on_solo)
	_spacer(left, 8)
	_button(left, "Brightness", func() -> void: get_tree().change_scene_to_file(GameConfig.CALIBRATION))
	_button(left, "Look-dev: Main Street corner (VS-0)", func() -> void: get_tree().change_scene_to_file(GameConfig.LOOKDEV_CORNER))
	_spacer(left, 8)
	_button(left, "Quit", func() -> void: get_tree().quit())
	_spacer(left, 18)
	_status = _label(left, Game.last_menu_message, 14, Color(0.85, 0.6, 0.45))
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 10)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(right)

	_label(right, "HOST A PRIVATE SESSION", 16, INK)
	var hrow := HBoxContainer.new()
	right.add_child(hrow)
	_host_port = _spin(hrow, "UDP port", 1024, 65535, GameConfig.DEFAULT_PORT)
	_host_max = _spin(hrow, "Investigators", 2, GameConfig.MAX_PLAYERS, GameConfig.MAX_PLAYERS)
	_host_pass = _line(right, "Session password (optional)")
	_button(right, "Host session", _on_host)
	_spacer(right, 16)

	_label(right, "JOIN A SESSION", 16, INK)
	_join_addr = _line(right, "Room code, or address (192.168.1.20, [2001:db8::1])")
	var jrow := HBoxContainer.new()
	right.add_child(jrow)
	_join_port = _spin(jrow, "UDP port (ignored for room codes)", 1024, 65535, GameConfig.DEFAULT_PORT)
	_join_pass = _line(right, "Session password (if the host set one)")
	_button(right, "Join", _on_join)
	_spacer(right, 16)

	_label(right, "CONNECTION CHECK", 16, INK)
	_button(right, "Check my network (asks your router, changes nothing)", _on_diagnose)
	_diag = _label(right, "LAN addresses: %s" % ", ".join(NetDiagnostics.lan_addresses()), 13, DIM)
	_diag.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	Net.status_changed.connect(func(t: String) -> void: _status.text = t)
	Net.join_failed.connect(func(t: String) -> void: _status.text = t)


func _label(parent: Control, text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l


func _button(parent: Control, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


func _spin(parent: Control, text: String, lo: int, hi: int, value: int) -> SpinBox:
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(box)
	_label(box, text, 12, DIM)
	var s := SpinBox.new()
	s.min_value = lo
	s.max_value = hi
	s.value = value
	box.add_child(s)
	return s


func _line(parent: Control, placeholder: String) -> LineEdit:
	var l := LineEdit.new()
	l.placeholder_text = placeholder
	parent.add_child(l)
	return l


func _spacer(parent: Control, h: float) -> void:
	var c := Control.new()
	c.custom_minimum_size.y = h
	parent.add_child(c)


func _save_name() -> void:
	Settings.player_name = _name.text.strip_edges() if _name.text.strip_edges() != "" else "Investigator"
	Settings.save_settings()


func _on_solo() -> void:
	_save_name()
	Net.start_solo()


func _on_host() -> void:
	_save_name()
	Net.host(int(_host_port.value), int(_host_max.value), _host_pass.text)


func _on_join() -> void:
	_save_name()
	Net.join(_join_addr.text, int(_join_port.value), Settings.player_name, _join_pass.text)


func _on_diagnose() -> void:
	_diag.text = "Asking the router…"
	NetDiagnostics.diagnose_async(func(r: Dictionary) -> void:
		if not is_instance_valid(_diag):
			return
		var v6 := Array(NetDiagnostics.lan_addresses()).filter(func(a: String) -> bool: return a.contains(":"))
		var text := NetDiagnostics.describe(r.kind)
		text += "\nIPv6 global address: %s" % ("yes — friends with IPv6 may connect directly (router firewall permitting)" if not v6.is_empty() else "none")
		_diag.text = text)
