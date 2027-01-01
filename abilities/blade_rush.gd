class_name BladeRush
extends Ability
## Dash to the enemy nearest the crosshair (15 m, clear line) and strike for 100.

var _target: Node3D
var _done := false


func find_target() -> Node3D:
	var c := player.center()
	var fwd := -player.rig.look_basis().z
	var best: Node3D = null
	var best_a := deg_to_rad(param("cone", 28.0))
	for e in Combat.enemies_near(player, c, param("range", 15.0), player.team):
		var a := fwd.angle_to(e.center() - c)
		if a < best_a and Combat.line_of_sight(player, c, e.center()):
			best = e
			best_a = a
	return best


func _activate() -> bool:
	_target = find_target()
	if _target == null:
		player.notice.emit("No target in range")
		player.sound("empty", -8, 0.0, 0.0, "")
		return false
	return true


func _start() -> void:
	_done = false
	player.visual.fire("full", "Rush", 1.5)
	player.sound("dash", 0, 0.0, 38.0, "ability")
	player.visual.trail_ghosts(0.5)


func _tick_active(_delta: float) -> void:
	if not is_instance_valid(_target) or not _target.health.is_alive():
		cancel()
		return
	var to: Vector3 = _target.center() - player.center()
	var flat := Vector3(to.x, 0, to.z)
	if flat.length() <= 1.5 + float(_target.body_radius):
		_done = true
		Combat.hit(_target, param("damage", 100.0), player, _target.center())
		Effects.instance.burst(_target.center(), Color(0.65, 0.25, 1.0), 1.7)
		Sfx.play_at("blade_hit", _target.center(), 3)
		player.rig.add_shake(0.6)
		cancel()
		return
	player.force_motion(to.normalized() * float(param("speed", 34.0)), 0.1, false)


func _finish() -> void:
	player.stop_forced_motion()
	player.visual.blade_trail(false)
	_target = null
