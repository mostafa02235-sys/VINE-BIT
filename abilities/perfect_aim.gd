class_name PerfectAim
extends Ability
## HAWK ultimate: for 8 s the bow follows visible enemies up to 100 m, leads their movement and
## draws 60 % faster. Swipe sideways to change target. Never locks through walls.

var target: Node3D
var _last_pos := Vector3.ZERO
var _velocity := Vector3.ZERO
var _swipe := 0.0
var _hold := 0.0
var _lost := 0.0
var _scan := 0.0


func _activate() -> bool:
	return true


func _start() -> void:
	player.effects.add("perfect_aim", data.display_name, data.duration, {"attack_speed": param("draw_speed", 1.6)}, Color("4dff7c"))
	player.visual.fire("ability", "Transform", 1.4)
	player.screen_tint.emit(Color(0.0, 0.13, 0.05), data.duration)
	player.sound("ult_hawk", 0, 0.0, 80.0, "ultimate")
	Effects.instance.ring(player.global_position, Color(0.25, 1, 0.45), 7.0, 0.7)
	player.visual.start_aura(Color(0.25, 1.0, 0.45), data.duration)
	player.rig.ultimate_shot()
	target = null
	_lost = 0.0
	_scan = 0.0


## Valid = alive, in range, on screen side of the camera and with a clear line of sight.
func valid(e: Node3D) -> bool:
	if not is_instance_valid(e) or not e.is_inside_tree() or not e.health.is_alive():
		return false
	var eye := player.global_position + Vector3.UP * player.eye_height()
	var p: Vector3 = e.center()
	return eye.distance_to(p) <= float(param("range", 100.0)) and Combat.line_of_sight(player, eye, p)


func candidates() -> Array[Node3D]:
	var fwd := -player.rig.look_basis().z
	var eye := player.global_position + Vector3.UP * player.eye_height()
	var out := Combat.enemies(get_tree(), player.team).filter(func(e: Node3D) -> bool:
		return fwd.angle_to(e.center() - eye) < deg_to_rad(55.0) and valid(e))
	out.sort_custom(func(a: Node3D, b: Node3D) -> bool: return fwd.angle_to(a.center() - eye) < fwd.angle_to(b.center() - eye))
	return out


## Next valid target to the left (-1) or right (+1) of the current one.
func switch_target(side: int) -> bool:
	var right := player.rig.look_basis().x
	var best: Node3D = null
	var best_v := INF
	var eye := player.global_position + Vector3.UP * player.eye_height()
	var here := right.dot((target.center() - eye).normalized()) if is_instance_valid(target) else 0.0
	for e in candidates():
		if e == target:
			continue
		var v: float = (right.dot((e.center() - eye).normalized()) - here) * side
		if v > 0.0 and v < best_v:
			best = e
			best_v = v
	if best == null:
		return false
	_set_target(best)
	return true


func _set_target(e: Node3D) -> void:
	target = e
	_velocity = Vector3.ZERO
	_last_pos = e.center() if e else Vector3.ZERO
	_hold = 0.35
	if e:
		player.sound("lock", -8, 0.0, 0.0, "")


## Where to point so the arrow meets the moving target, including arrow drop.
func aim_solution() -> Vector3:
	var bow := player.abilities.primary as EnergyBow
	var from := player.muzzle_position()
	var goal: Vector3 = target.head_position() if target.has_method("head_position") else target.center()
	var speed := bow.speed_for(maxf(bow.charge, 0.6))
	var t := from.distance_to(goal) / speed
	for i in 3:
		t = from.distance_to(goal + _velocity * t) / speed
	return goal + _velocity * t + Vector3.UP * 0.5 * bow.gravity() * t * t


func _tick_active(delta: float) -> void:
	_hold = maxf(_hold - delta, 0.0)
	_scan -= delta
	if _scan <= 0.0:
		_scan = 1.6
		Effects.instance.ring(player.global_position, Color(0.25, 1, 0.45), 9.0, 1.2)
	_swipe = lerpf(_swipe, 0.0, 1.0 - exp(-6.0 * delta)) + player.rig.last_look.x
	if absf(_swipe) > 0.16 and _hold <= 0.0:
		switch_target(signi(int(signf(_swipe))))
		_swipe = 0.0
	if target != null and not valid(target):
		_lost += delta
		if _lost > 0.25 or not is_instance_valid(target) or not target.health.is_alive():
			target = null
	else:
		_lost = 0.0
	if target == null:
		var c := candidates()
		if not c.is_empty():
			_set_target(c[0])
	if target:
		var p: Vector3 = target.center()
		_velocity = _velocity.lerp((p - _last_pos) / delta, 0.2)
		_last_pos = p
		player.rig.guide_to(aim_solution(), 1.0 - exp(-13.0 * delta))


func _finish() -> void:
	target = null
	player.effects.remove("perfect_aim")
	player.visual.stop_aura()
	player.screen_tint.emit(Color.BLACK, 0.0)
