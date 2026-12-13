class_name RadioSet
extends Interactable
## A shared radio receiver. On/off is world state; the audio itself plays
## locally on every peer (spatialised), so everyone hears the same radio.

var _player: AudioStreamPlayer3D
var _lamp: MeshInstance3D


func _ready() -> void:
	if state_key == "":
		state_key = "radio/%s" % interact_id
	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.42, 0.24, 0.22)
	body.mesh = bm
	body.material_override = Greybox.mat(Color(0.22, 0.2, 0.17), 0.6)
	body.position.y = 0.12
	add_child(body)
	_lamp = MeshInstance3D.new()
	var lm := BoxMesh.new()
	lm.size = Vector3(0.16, 0.05, 0.01)
	_lamp.mesh = lm
	_lamp.material_override = Greybox.mat(Color(0.1, 0.08, 0.05))
	_lamp.position = Vector3(-0.08, 0.16, 0.111)
	add_child(_lamp)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = bm.size
	cs.shape = shape
	cs.position.y = 0.12
	add_child(cs)
	_player = AudioStreamPlayer3D.new()
	_player.stream = Audio.looped("res://assets/audio/sfx/sfx_radio_static_loop.wav")
	_player.bus = &"SFX"
	_player.unit_size = 3.0
	_player.max_distance = 25.0
	add_child(_player)
	super._ready()


func get_prompt() -> String:
	return "Switch radio off" if WorldState.get_value(state_key, false) else "Switch radio on"


func server_interact(_peer_id: int) -> void:
	WorldState.server_set(state_key, not WorldState.get_value(state_key, false))


func _on_state(_key: String, value: Variant) -> void:
	if value:
		_player.play()
		_lamp.material_override = Greybox.emissive(Color(1.0, 0.62, 0.25), 2.0)
	else:
		_player.stop()
		_lamp.material_override = Greybox.mat(Color(0.1, 0.08, 0.05))
