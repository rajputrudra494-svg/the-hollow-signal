extends Node
## Rendering cost benchmark (research tool, not gameplay).
## Loads the prototype level in solo, then measures GPU frame time for each
## rendering feature in turn, at two viewpoints, with V-Sync off.
##
## Run:  Godot_v4.8-stable_win64_console.exe --path game res://scenes/tests/render_bench.tscn
## Output: printed table + builds/bench/render_bench.csv (relative to repo)

const SETTLE := 1.0
const SAMPLE := 3.0

var _env: Environment
var _vp_rid: RID
var _extra_lights: Array[Light3D] = []
var _rows: Array[String] = []


func _ready() -> void:
	_detach_and_run.call_deferred()


## Survive the scene change that start_solo() performs: move to the root and
## stop being the "current scene", which change_scene_to_file() would free.
func _detach_and_run() -> void:
	reparent(get_tree().root)
	get_tree().current_scene = null
	_run()


func _run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Net.start_solo()
	await Game.level_ready
	while Game.get_local_player() == null:
		await get_tree().process_frame
	for c in Game.current_level.get_children():
		if c is WorldEnvironment:
			_env = c.environment
	_vp_rid = get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(_vp_rid, true)
	print("GPU: %s | %s | %s" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_api_version(), get_viewport().get_visible_rect().size])
	_rows.append("view,config,avg_fps,gpu_ms,cpu_ms,vram_mb")

	var views := {
		"street": [Vector3(-17.0, 0.2, 1.5), -PI / 2.0, 0.0],
		"interior": [Vector3(-7.0, 0.2, -7.0), deg_to_rad(25), -0.15],
	}
	WorldState.server_set("door/field_office", true)
	WorldState.server_set("light/field_office", true)
	for view: String in views:
		var v: Array = views[view]
		var p := Game.get_local_player()
		p.teleport_to(v[0], v[1])
		p.head.rotation.x = v[2]
		await _measure(view, "baseline (depth fog, glow, moon+flashlight shadows)")
		await _toggle(view, "+ volumetric fog (default quality)", func(on: bool) -> void:
			_env.volumetric_fog_enabled = on
			_env.volumetric_fog_density = 0.03)
		await _toggle(view, "+ SSAO", func(on: bool) -> void: _env.ssao_enabled = on)
		await _toggle(view, "+ SSIL", func(on: bool) -> void: _env.ssil_enabled = on)
		await _toggle(view, "+ SDFGI", func(on: bool) -> void: _env.sdfgi_enabled = on)
		await _toggle(view, "+ SSR", func(on: bool) -> void: _env.ssr_enabled = on)
		await _toggle(view, "- moon shadows", func(on: bool) -> void: _set_moon_shadow(not on))
		await _toggle(view, "FSR 1.0 @ 0.67 render scale", func(on: bool) -> void: _set_scale(Viewport.SCALING_3D_MODE_FSR, 0.67 if on else 1.0))
		await _toggle(view, "FSR 2.2 @ 0.67 render scale", func(on: bool) -> void: _set_scale(Viewport.SCALING_3D_MODE_FSR2, 0.67 if on else 1.0))
		await _toggle(view, "1.5x render scale (~1080p cost)", func(on: bool) -> void: _set_scale(Viewport.SCALING_3D_MODE_BILINEAR, 1.5 if on else 1.0))
		await _toggle(view, "+ 5 teammate flashlights (no shadows)", func(on: bool) -> void: _set_extra_lights(on, false))
		await _toggle(view, "+ 5 teammate flashlights (WITH shadows)", func(on: bool) -> void: _set_extra_lights(on, true))
		await _toggle(view, "Low preset: FSR1 0.67 + no moon shadow", func(on: bool) -> void:
			_set_scale(Viewport.SCALING_3D_MODE_FSR, 0.67 if on else 1.0)
			_set_moon_shadow(not on))
		await _toggle(view, "Medium-ish: vol fog + SSAO", func(on: bool) -> void:
			_env.volumetric_fog_enabled = on
			_env.ssao_enabled = on)

	var dir := ProjectSettings.globalize_path("res://").path_join("../builds/bench")
	DirAccess.make_dir_recursive_absolute(dir)
	var f := FileAccess.open(dir.path_join("render_bench.csv"), FileAccess.WRITE)
	f.store_string("\n".join(_rows) + "\n")
	f.close()
	print("saved %s" % dir.path_join("render_bench.csv"))
	get_tree().quit(0)


func _toggle(view: String, label: String, setter: Callable) -> void:
	setter.call(true)
	await _measure(view, label)
	setter.call(false)


func _measure(view: String, label: String) -> void:
	await get_tree().create_timer(SETTLE).timeout
	var frames := Engine.get_frames_drawn()
	var t0 := Time.get_ticks_usec()
	var gpu := 0.0
	var cpu := 0.0
	var n := 0
	while Time.get_ticks_usec() - t0 < SAMPLE * 1_000_000:
		await get_tree().process_frame
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(_vp_rid)
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(_vp_rid) + RenderingServer.get_frame_setup_time_cpu()
		n += 1
	var fps := (Engine.get_frames_drawn() - frames) / ((Time.get_ticks_usec() - t0) / 1_000_000.0)
	var vram := Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0
	var row := "%s,%s,%.1f,%.2f,%.2f,%.0f" % [view, label, fps, gpu / n, cpu / n, vram]
	_rows.append(row)
	print("%-9s %-52s %6.1f fps  gpu %6.2f ms  cpu %5.2f ms  vram %4.0f MB" % [view, label, fps, gpu / n, cpu / n, vram])


func _set_scale(mode: Viewport.Scaling3DMode, scale: float) -> void:
	var vp := get_viewport()
	vp.scaling_3d_mode = mode
	vp.scaling_3d_scale = scale


func _set_moon_shadow(on: bool) -> void:
	for c in Game.current_level.get_children():
		if c is DirectionalLight3D:
			c.shadow_enabled = on


func _set_extra_lights(on: bool, shadows: bool) -> void:
	for l in _extra_lights:
		l.queue_free()
	_extra_lights.clear()
	if not on:
		return
	var p := Game.get_local_player()
	for i in 5:
		var s := SpotLight3D.new()
		s.spot_range = 16.0
		s.spot_angle = 24.0
		s.light_energy = 3.0
		s.shadow_enabled = shadows
		Game.current_level.add_child(s)
		s.global_position = p.global_position + Vector3(-1.0 - i * 0.6, 1.6, (i - 2) * 0.7)
		s.look_at(p.global_position + (-p.global_transform.basis.z) * 10.0 + Vector3(0, 0.5 + i * 0.2, (i - 2) * 1.5))
		_extra_lights.append(s)
