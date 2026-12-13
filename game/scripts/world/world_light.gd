class_name WorldLight
extends Node3D
## A light whose on/off state is shared world state (lamps, streetlights).
## Flicker is a local presentation effect the Horror Director can request.

@export var state_key: String = ""
@export var light_color := Color(1.0, 0.72, 0.42)
@export var energy := 3.0
@export var light_range := 11.0
@export var spot := true
@export var cast_shadows := false
@export var buzz := true

var light: Light3D
var _bulb: MeshInstance3D
var _hum: AudioStreamPlayer3D
var _on := false
var _flicker_tween: Tween


func _ready() -> void:
	if spot:
		var s := SpotLight3D.new()
		s.spot_range = light_range
		s.spot_angle = 55.0
		s.spot_attenuation = 0.8
		s.rotation_degrees.x = -90
		light = s
	else:
		var o := OmniLight3D.new()
		o.omni_range = light_range
		light = o
	light.light_color = light_color
	light.light_energy = energy
	light.shadow_enabled = cast_shadows
	add_child(light)
	_bulb = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.12
	sm.height = 0.2
	_bulb.mesh = sm
	add_child(_bulb)
	if buzz:
		_hum = AudioStreamPlayer3D.new()
		_hum.stream = Audio.looped("res://assets/audio/sfx/sfx_light_buzz_loop.wav")
		_hum.bus = &"SFX"
		_hum.volume_db = -14.0
		_hum.unit_size = 2.0
		_hum.max_distance = 14.0
		add_child(_hum)
	WorldState.changed.connect(_on_world_changed)
	_set_on(bool(WorldState.get_value(state_key, false)), true)


func _on_world_changed(key: String, value: Variant) -> void:
	if key == state_key:
		_set_on(bool(value), false)


func _set_on(on: bool, instant: bool) -> void:
	_on = on
	if _flicker_tween:
		_flicker_tween.kill()
	light.visible = on
	light.light_energy = energy
	_bulb.material_override = Greybox.emissive(light_color, 3.0) if on else Greybox.mat(Color(0.2, 0.2, 0.18), 0.4)
	if _hum:
		if on:
			_hum.play()
		else:
			_hum.stop()
	if not instant:
		Audio.play_at("res://assets/audio/sfx/sfx_relay_click.wav", global_position, -4.0)


## Local-only visual effect. duration in seconds.
func flicker(duration: float, end_on: bool) -> void:
	if _flicker_tween:
		_flicker_tween.kill()
	_flicker_tween = create_tween()
	var steps := int(duration / 0.07)
	var calm := Settings.reduce_flashing
	for i in steps:
		var e := randf_range(0.0, 1.0) * energy
		if calm:
			e = lerpf(energy * 0.4, energy, randf())
		_flicker_tween.tween_callback(func() -> void:
			light.visible = true
			light.light_energy = e)
		_flicker_tween.tween_interval(randf_range(0.03, 0.12) if not calm else 0.15)
	_flicker_tween.tween_callback(func() -> void:
		light.visible = end_on and _on
		light.light_energy = energy)
