class_name FireDash
extends Ability
## Dash 12 m forward, burning every enemy crossed once and leaving a trail of fire.

var _hit := {}
var _last := Vector3.ZERO
var _travelled := 0.0


func _activate() -> bool:
	var dir := player.flat_aim()
	if player.input.move.length() > 0.3:
		dir = player.wish_direction()
	var time: float = data.duration
	player.force_motion(dir * float(param("distance", 12.0)) / time, time, true)
	return true


func _start() -> void:
	_hit.clear()
	_last = player.global_position
	_travelled = 0.0
	player.visual.fire("full", "DashPose", 1.6)
	player.rig.add_shake(0.35)
	player.sound("dash", 0, 0.0, 38.0, "ability")
	Effects.instance.burst(player.center(), Color(1, 0.35, 0.08), 1.3)
	player.visual.trail_ghosts(data.duration + 0.05)


func _tick_active(_delta: float) -> void:
	var now := player.global_position
	_travelled += now.distance_to(_last)
	Effects.instance.flame(now)
	for e in Combat.victims(player):
		if _hit.has(e):
			continue
		var c: Vector3 = e.center()
		var p := Geometry3D.get_closest_point_to_segment(c, _last + Vector3.UP, now + Vector3.UP)
		if p.distance_to(c) < float(param("width", 1.5)):
			_hit[e] = true
			Combat.hit(e, param("damage", 60.0), player, c)
			Effects.instance.burst(c, Color(1, 0.4, 0.1))
	_last = now


func _finish() -> void:
	player.stop_forced_motion()
	if player.input.move.length() < 0.3:
		player.velocity = Vector3.ZERO # exactly the dash distance, no slide afterwards
	_hit.clear()
