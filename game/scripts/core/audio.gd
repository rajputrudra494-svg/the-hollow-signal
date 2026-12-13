class_name Audio
extends RefCounted
## Small audio helpers. Local playback only — networking decides WHEN a
## sound happens; each peer plays it itself.

static var _loop_cache: Dictionary = {}


## Returns a looping copy of a WAV stream.
static func looped(path: String) -> AudioStream:
	if _loop_cache.has(path):
		return _loop_cache[path]
	var src := load(path) as AudioStreamWAV
	if src == null:
		push_warning("Missing audio: %s" % path)
		return null
	var s := src.duplicate() as AudioStreamWAV
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_begin = 0
	s.loop_end = int(s.get_length() * s.mix_rate)
	_loop_cache[path] = s
	return s


## Fire-and-forget positional sound.
static func play_at(path: String, position: Vector3, volume_db := 0.0, bus := &"SFX", pitch := 1.0) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.current_scene == null:
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = load(path)
	p.volume_db = volume_db
	p.bus = bus
	p.pitch_scale = pitch
	p.max_distance = 60.0
	p.unit_size = 4.0
	tree.current_scene.add_child(p)
	p.global_position = position
	p.finished.connect(p.queue_free)
	p.play()


## Fire-and-forget non-positional sound (inside the listener's head).
static func play_2d(path: String, volume_db := 0.0, bus := &"SFX") -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.current_scene == null:
		return
	var p := AudioStreamPlayer.new()
	p.stream = load(path)
	p.volume_db = volume_db
	p.bus = bus
	tree.current_scene.add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


## Smoothly fade a whole bus (used for the "Silence" effect).
static func fade_bus(bus_name: String, to_db: float, seconds: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return
	var tree := Engine.get_main_loop() as SceneTree
	var from_db := AudioServer.get_bus_volume_db(idx)
	var tw := tree.create_tween()
	tw.tween_method(func(v: float) -> void: AudioServer.set_bus_volume_db(idx, v), from_db, to_db, seconds)
