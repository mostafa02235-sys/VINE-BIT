class_name GrapplingArrow
extends Ability
## Shoots a hook up to 35 m and pulls HAWK to it. The pull is ordinary collision movement,
## so it can never pass through solid geometry.

var _anchor := Vector3.ZERO
var _pulling := false
var _stuck := 0.0
var _rope: MeshInstance3D


func _activate() -> bool:
	var reach: float = param("range", 35.0)
	player.launch("grapple", {"damage": 0.0, "speed": 95.0, "radius": 0.06, "range": reach, "on_world": _on_anchor, "on_miss": _on_miss, "world_only": true})
	player.visual.fire("attack", "BowRelease", 1.4)
	player.sound("grapple", -3, 0.0, 38.0, "ability")
	return true


func _on_miss() -> void:
	cooldown_left = minf(cooldown_left, float(param("miss_cooldown", 1.5)))


func _on_anchor(point: Vector3, normal: Vector3) -> void:
	if not is_inside_tree() or not player.health.is_alive():
		return
	# aim slightly off the surface and a little above ledges
	_anchor = point + normal * 0.5 + (Vector3.UP * 0.6 if normal.y < 0.6 else Vector3.ZERO)
	_pulling = true
	_stuck = 0.0
	active = true
	time_left = 3.0
	player.sound("grapple_pull", -4, 0.0, 38.0, "ability")


func _tick_active(delta: float) -> void:
	if not _pulling:
		return
	var from := player.global_position + Vector3.UP * 0.9
	var to := _anchor - from
	if to.length() < 1.3:
		cancel()
		return
	player.force_motion(to.normalized() * float(param("pull_speed", 27.0)), 0.1, false)
	_stuck = _stuck + delta if player.last_step < 0.05 else 0.0
	if _stuck > 0.2:
		cancel()


func _process(_delta: float) -> void:
	if _pulling:
		if _rope == null:
			_rope = Effects.instance.rope(Color(0.3, 1.0, 0.45))
		Effects.instance.stretch(_rope, player.visual.hand_position("l"), _anchor)


func _finish() -> void:
	if _pulling:
		_pulling = false
		player.stop_forced_motion()
		if player.health.is_alive():
			player.velocity = player.velocity.limit_length(9.0)
			player.velocity.y = maxf(player.velocity.y, 5.5) # hop over the edge
	if is_instance_valid(_rope):
		_rope.queue_free()
	_rope = null


func _exit_tree() -> void:
	if is_instance_valid(_rope):
		_rope.queue_free()
