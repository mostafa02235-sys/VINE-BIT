extends Node
## Autoload "Sfx". Pooled one-shot players on the SFX bus.

const DIR := "res://audio/sfx/"
const NAMES := ["barrier", "blade_hit", "blade_wave", "blaster", "bow_draw", "bow_ready", "bow_release", "dash", "deflect_hit", "deflect_up", "eliminate", "empty", "enemy_charge", "enemy_shot", "fire_orb", "grapple", "grapple_pull", "heal", "hit_marker", "hurt", "impact", "impact_light", "jump", "land", "lock", "push", "recharge", "recharged", "ricochet", "scan", "shield_break", "shield_hit", "slash_1", "slash_2", "slash_3", "step_0", "step_1", "step_2", "step_3", "ui_play", "ui_tap", "ult_end", "ult_hawk", "ult_nova", "ult_raven", "ult_ready", "ult_striker"]

var _streams := {}
var _flat: Array[AudioStreamPlayer] = []
var _spatial: Array[AudioStreamPlayer3D] = []
var _i := 0
var _j := 0
var _pad: AudioStreamPlayer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for n: String in NAMES:
		_streams[n] = load(DIR + n + ".wav")
	for i in 10:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_flat.append(p)
	for i in 14:
		var p := AudioStreamPlayer3D.new()
		p.bus = "SFX"
		p.unit_size = 14.0
		p.max_distance = 110.0
		p.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(p)
		_spatial.append(p)
	_pad = AudioStreamPlayer.new()
	_pad.bus = "SFX"
	var s: AudioStreamWAV = load(DIR + "lobby_pad.wav")
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_begin = 0
	s.loop_end = int(s.get_length() * s.mix_rate)
	_pad.stream = s
	_pad.volume_db = -14.0
	add_child(_pad)


func play(n: String, db := 0.0, pitch_var := 0.0) -> void:
	var p := _flat[_i]
	_i = (_i + 1) % _flat.size()
	p.stream = _streams[n]
	p.volume_db = db
	p.pitch_scale = 1.0 + randf_range(-pitch_var, pitch_var)
	p.play()


func play_at(n: String, pos: Vector3, db := 0.0, pitch_var := 0.06) -> void:
	var p := _spatial[_j]
	_j = (_j + 1) % _spatial.size()
	p.stream = _streams[n]
	p.volume_db = db
	p.pitch_scale = 1.0 + randf_range(-pitch_var, pitch_var)
	p.global_position = pos
	p.play()


func pad(on: bool) -> void:
	if on and not _pad.playing:
		_pad.play()
	elif not on:
		_pad.stop()
