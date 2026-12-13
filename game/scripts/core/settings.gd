extends Node
## Player settings (local only, never networked) + input map + audio buses.
## Stored in user://settings.cfg  (%APPDATA%\TheHollowSignal on Windows).

signal changed

const PATH := "user://settings.cfg"

var mouse_sensitivity: float = 0.0025
var fov: float = 75.0
var master_volume_db: float = 0.0
var player_name: String = ""
## Accessibility: reduces flicker / strobe intensity of horror lighting.
var reduce_flashing: bool = false
var captions: bool = true


func _ready() -> void:
	_setup_input()
	_setup_audio_buses()
	load_settings()


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) == OK:
		mouse_sensitivity = cfg.get_value("input", "mouse_sensitivity", mouse_sensitivity)
		fov = cfg.get_value("video", "fov", fov)
		master_volume_db = cfg.get_value("audio", "master_db", master_volume_db)
		player_name = cfg.get_value("player", "name", player_name)
		reduce_flashing = cfg.get_value("accessibility", "reduce_flashing", reduce_flashing)
		captions = cfg.get_value("accessibility", "captions", captions)
	if player_name.strip_edges().is_empty():
		player_name = "Investigator"
	apply()


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("input", "mouse_sensitivity", mouse_sensitivity)
	cfg.set_value("video", "fov", fov)
	cfg.set_value("audio", "master_db", master_volume_db)
	cfg.set_value("player", "name", player_name)
	cfg.set_value("accessibility", "reduce_flashing", reduce_flashing)
	cfg.set_value("accessibility", "captions", captions)
	cfg.save(PATH)


func apply() -> void:
	AudioServer.set_bus_volume_db(0, master_volume_db)
	changed.emit()


func _setup_input() -> void:
	var keys := {
		&"move_forward": [KEY_W, KEY_UP],
		&"move_back": [KEY_S, KEY_DOWN],
		&"move_left": [KEY_A, KEY_LEFT],
		&"move_right": [KEY_D, KEY_RIGHT],
		&"sprint": [KEY_SHIFT],
		&"crouch": [KEY_CTRL, KEY_C],
		&"interact": [KEY_E],
		&"flashlight": [KEY_F],
		&"journal": [KEY_TAB, KEY_J],
		&"pause": [KEY_ESCAPE],
	}
	for action: StringName in keys:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for code: int in keys[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = code as Key
			InputMap.action_add_event(action, ev)
	# Controller-ready: the architecture reads actions, never raw keys.
	var pad := {
		&"interact": JOY_BUTTON_A, &"flashlight": JOY_BUTTON_Y,
		&"journal": JOY_BUTTON_BACK, &"pause": JOY_BUTTON_START,
		&"sprint": JOY_BUTTON_LEFT_STICK, &"crouch": JOY_BUTTON_B,
	}
	for action: StringName in pad:
		var jb := InputEventJoypadButton.new()
		jb.button_index = pad[action]
		InputMap.action_add_event(action, jb)


func _setup_audio_buses() -> void:
	# Separate buses so the Horror Director can silence ambience without
	# muting event audio, and so players get separate volume sliders later.
	for bus_name in ["Ambience", "SFX", "Voice", "Music", "UI"]:
		if AudioServer.get_bus_index(bus_name) == -1:
			AudioServer.add_bus()
			var idx := AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, &"Master")
