extends Node3D
## Brightness calibration (accessibility, visual plan 4.6). Shown on first
## launch and from the main menu.
##
## The three emblems are real 3D objects rendered through the same AgX
## tonemapper and exposure as the game (EnvironmentProfile), so the setting
## the player picks here is exactly what the game uses. The player raises
## brightness until the faint emblem is barely visible.

const EMBLEM := preload("res://assets/textures/vs0/emblem.png")
const INK := Color(0.86, 0.82, 0.72)
const DIM := Color(0.55, 0.53, 0.48)
## Emblem albedo values (sRGB): just above black, dark, clearly visible.
const LEVELS := [0.083, 0.13, 0.3]
const LABELS := ["barely visible", "visible", "clearly visible"]

## Scene to open when the player confirms (set before changing scene).
static var return_scene: String = ""

var _slider: HSlider
var _value: Label
var _start_brightness := 1.0


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_start_brightness = Settings.brightness
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0)
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 0.8
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var profile := EnvironmentProfile.new()
	profile.world_environment = we
	profile.base_exposure = 1.0          # the exposure Vesper's levels are lit for
	profile.control_viewport = false
	add_child(profile)
	var cam := Camera3D.new()
	cam.fov = 40.0
	add_child(cam)
	cam.position = Vector3(0, 0.15, 3.2)
	for i in 3:
		var mi := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(0.7, 0.7)
		mi.mesh = q
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_texture = EMBLEM
		var v: float = LEVELS[i]
		m.albedo_color = Color(v, v, v)
		mi.material_override = m
		add_child(mi)
		mi.position = Vector3((i - 1) * 0.95, 0.35, 0)
	_build_ui()
	# Review hook: --calibration-shot=<png> saves a screenshot and quits.
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--calibration-shot="):
			await get_tree().create_timer(1.0).timeout
			get_viewport().get_texture().get_image().save_png(a.get_slice("=", 1))
			get_tree().quit(0)


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(root)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	box.position = Vector2(-300, -290)
	box.custom_minimum_size = Vector2(600, 0)
	box.add_theme_constant_override("separation", 12)
	root.add_child(box)
	# Emblem captions sit under each emblem.
	var caps := HBoxContainer.new()
	caps.alignment = BoxContainer.ALIGNMENT_CENTER
	caps.add_theme_constant_override("separation", 90)
	box.add_child(caps)
	for t in LABELS:
		var c := _label(caps, t, 13, DIM)
		c.custom_minimum_size.x = 140
		c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label(box, "BRIGHTNESS", 22, INK).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var info := _label(box, "Adjust until the LEFT emblem is barely visible and the RIGHT one is clearly visible.\nVesper is meant to be dark: if in doubt, choose the darker setting where you can still see the left emblem.", 14, DIM)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_slider = HSlider.new()
	_slider.min_value = 0.5
	_slider.max_value = 2.5
	_slider.step = 0.01
	_slider.value = Settings.brightness
	_slider.custom_minimum_size.x = 600
	_slider.value_changed.connect(_on_value)
	box.add_child(_slider)
	_value = _label(box, "", 13, DIM)
	_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	box.add_child(row)
	var reset := Button.new()
	reset.text = "Default"
	reset.pressed.connect(func() -> void: _slider.value = 1.0)
	row.add_child(reset)
	var ok := Button.new()
	ok.text = "Confirm"
	ok.pressed.connect(_confirm)
	row.add_child(ok)
	_on_value(_slider.value)
	_slider.grab_focus()


func _label(parent: Control, text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l


func _on_value(v: float) -> void:
	Settings.brightness = v
	Settings.apply()
	_value.text = "%d %%   (←/→ to adjust, Enter to confirm)" % roundi(v * 100.0)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_accept"):
		_confirm()
	elif event.is_action_pressed(&"ui_cancel") and Settings.calibrated:
		Settings.brightness = _start_brightness
		Settings.apply()
		_leave()


func _confirm() -> void:
	Settings.calibrated = true
	Settings.save_settings()
	_leave()


func _leave() -> void:
	var target := return_scene if return_scene != "" else GameConfig.MAIN_MENU
	return_scene = ""
	get_tree().change_scene_to_file(target)
