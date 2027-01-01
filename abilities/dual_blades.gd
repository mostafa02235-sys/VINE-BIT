class_name DualBlades
extends Ability
## RAVEN primary: three-hit combo 55 / 65 / 100, 3.5 m reach. Each swing hits a target once.

const CLIPS := ["Slash1", "Slash2", "Slash3"]
const LENGTH := [0.42, 0.42, 0.62] ## seconds per swing at normal attack speed
const WINDOW := [[0.28, 0.62], [0.28, 0.62], [0.36, 0.66]] ## part of the swing in which blades hurt

var combo := 0 ## next hit, 0..2
var _swing := -1
var _t := 0.0
var _len := 1.0
var _hit := {}
var _queued := false
var _since := 10.0
var _wave_sent := false


func swinging() -> bool:
	return _swing >= 0


func hold(_delta: float) -> void:
	if swinging():
		_queued = _t > 0.45
	elif not player.abilities.slots[1].active:
		try_activate()


func release() -> void:
	pass


func _activate() -> bool:
	if _since > float(param("combo_reset", 1.1)):
		combo = 0
	_swing = combo
	combo = (combo + 1) % 3
	_t = 0.0
	_len = LENGTH[_swing] / player.effects.factor("attack_speed")
	_hit.clear()
	_queued = false
	_wave_sent = false
	if Combat.recorder:
		Combat.recorder.on_shot(player)
	player.visual.fire("attack", CLIPS[_swing], player.visual.length_of(CLIPS[_swing]) / _len)
	player.visual.blade_trail(true)
	player.sound("slash_%d" % (_swing + 1), -3, 0.05, 24.0, "shot")
	return true


func _tick(delta: float) -> void:
	_since += delta
	if not swinging():
		return
	_t += delta / _len
	var w: Array = WINDOW[_swing]
	if _t >= w[0] and _t <= w[1] + delta / _len:
		_sweep()
		if not _wave_sent:
			_wave_sent = true
			if player.effects.has("phantom_blades"):
				_send_wave()
	if _t >= 1.0:
		_swing = -1
		_since = 0.0
		player.visual.blade_trail(false)
		if _queued and player.health.is_alive():
			try_activate()


## Volume test against every enemy: reach to the body surface, frontal arc, clear line.
func _sweep() -> void:
	var c := player.center()
	var fwd := player.flat_aim()
	var reach: float = param("range", 3.5)
	for e in Combat.victims(player):
		if _hit.has(e):
			continue
		var d: Vector3 = e.center() - c
		var flat := Vector3(d.x, 0, d.z)
		if flat.length() - float(e.body_radius) > reach or absf(d.y) > 1.9:
			continue
		if flat.length() > 0.8 and fwd.angle_to(flat) > deg_to_rad(float(param("arc", 130.0)) * 0.5):
			continue
		if not Combat.line_of_sight(player, c, e.center()):
			continue
		_hit[e] = true
		var at: Vector3 = e.center() - flat.normalized() * float(e.body_radius)
		Combat.hit(e, (param("damages", [55.0, 65.0, 100.0]) as Array)[_swing], player, at, {"primary": true})
		Effects.instance.burst(at, Color(0.65, 0.25, 1.0), 0.8 + 0.3 * _swing)
		Sfx.play_at("blade_hit", at, 0, 0.08)
		player.rig.add_shake(0.18 + 0.14 * _swing)


func _send_wave() -> void:
	var ult := player.abilities.ultimate()
	player.launch("blade", {
		"damage": ult.param("wave_damage", 95.0), "speed": 46.0, "radius": 0.55, "range": ult.param("wave_range", 60.0),
		"pierce": int(ult.param("wave_targets", 3)) - 1, "roll": [0.7, -0.7, 1.45][_swing],
	})
	player.sound("blade_wave", -4, 0.06, 38.0, "ability")


func reset() -> void:
	super()
	_swing = -1
	combo = 0
	_queued = false
	_hit.clear()
	player.visual.blade_trail(false)
