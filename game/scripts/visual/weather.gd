class_name VesperWeather
extends Node3D
## Drives Vesper's weather: the shader globals (vesper_wetness, vesper_wind,
## vesper_time), drizzle around the active camera, and the Silence freeze.
##
## The Silence (visual plan 2.1, decision V-3): set_silence(true) stops
## vesper_time (wind sway, fog drift, every animated shader) and freezes rain
## mid-air. Presentation only: the Horror Director decides *when* on the host
## and every peer calls set_silence locally, so it costs nothing on the network.

signal silence_changed(on: bool)

@export_range(0.0, 1.0) var wetness: float = 0.85
@export_range(0.0, 1.0) var wind: float = 0.45
@export var rain_enabled: bool = true
## Rain particle counts per preset (Low, Medium, High).
@export var rain_amounts: PackedInt32Array = [600, 1200, 2000]

var silent := false
var _time := 0.0
var _wind_now := 0.0
var _rain: GPUParticles3D


func _ready() -> void:
	add_to_group(&"quality_listeners")
	_wind_now = wind
	if rain_enabled:
		_build_rain()
	apply_quality(Settings.effective_quality())


func _exit_tree() -> void:
	RenderingServer.global_shader_parameter_set(&"vesper_wetness", 0.0)


func _process(delta: float) -> void:
	if not silent:
		_time += delta
	# Wind dies quickly when the Silence falls and returns slowly after it.
	var target := 0.0 if silent else wind
	_wind_now = move_toward(_wind_now, target, delta * (4.0 if silent else 0.4))
	RenderingServer.global_shader_parameter_set(&"vesper_time", _time)
	RenderingServer.global_shader_parameter_set(&"vesper_wind", _wind_now)
	RenderingServer.global_shader_parameter_set(&"vesper_wetness", wetness)
	if _rain and not silent:
		var cam := get_viewport().get_camera_3d()
		if cam:
			var fwd := -cam.global_transform.basis.z
			fwd.y = 0.0
			_rain.global_position = cam.global_position + Vector3(0, 4.0, 0) + fwd.normalized() * 4.0


func set_silence(on: bool) -> void:
	if on == silent:
		return
	silent = on
	if _rain:
		_rain.speed_scale = 0.0 if on else 1.0
	silence_changed.emit(on)


func set_rain(on: bool) -> void:
	if _rain:
		_rain.emitting = on


func apply_quality(q: int) -> void:
	if _rain:
		var amount := rain_amounts[clampi(q, 0, rain_amounts.size() - 1)]
		if _rain.amount != amount:
			_rain.amount = amount


func _build_rain() -> void:
	_rain = GPUParticles3D.new()
	_rain.name = "Rain"
	_rain.local_coords = false
	_rain.lifetime = 1.15
	_rain.preprocess = 1.2
	_rain.amount = rain_amounts[0]
	_rain.visibility_aabb = AABB(Vector3(-14, -16, -14), Vector3(28, 24, 28))
	_rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rain.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(10, 3, 10)
	pm.direction = Vector3(0.08, -1.0, 0.03)
	pm.spread = 3.0
	pm.initial_velocity_min = 9.0
	pm.initial_velocity_max = 11.5
	pm.gravity = Vector3(0, -3.0, 0)
	_rain.process_material = pm
	var quad := QuadMesh.new()
	quad.size = Vector2(0.012, 0.42)
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://shaders/rain.gdshader")
	quad.material = sm
	_rain.draw_pass_1 = quad
	add_child(_rain)
