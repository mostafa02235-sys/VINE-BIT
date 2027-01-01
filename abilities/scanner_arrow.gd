class_name ScannerArrow
extends Ability
## Arrow that sticks and reveals enemies within 25 m through walls for 6 seconds.

var _point := Vector3.ZERO
var _seen: Array[Node3D] = []
var _pulse := 0.0


func _activate() -> bool:
	player.launch("scan_arrow", {"damage": 0.0, "speed": 80.0, "gravity": 7.0, "radius": 0.06, "on_world": _on_world, "on_target": _on_target})
	player.visual.fire("attack", "BowRelease", 1.4)
	player.sound("bow_release", -4, 0.0, 30.0, "shot")
	return true


func _on_world(p: Vector3, _normal: Vector3) -> void:
	_scan(p)


func _on_target(_target: Node3D, p: Vector3) -> void:
	_scan(p)


func _scan(p: Vector3) -> void:
	if not is_inside_tree() or not player.health.is_alive():
		return
	_point = p
	_pulse = 0.0
	active = true
	time_left = param("reveal_time", 6.0)
	Sfx.play_at("scan", p, 4)


func revealed() -> Array[Node3D]:
	return _seen


func _tick_active(delta: float) -> void:
	_pulse -= delta
	if _pulse <= 0.0:
		_pulse = 1.5
		Effects.instance.ring(_point, Color(0.25, 1.0, 0.45), param("radius", 25.0), 1.0)
	var now := Combat.enemies_near(player, _point, param("radius", 25.0), player.team)
	for e in now:
		if not _seen.has(e):
			_seen.append(e)
			if player.team == 0: # outlines are drawn for the local team only; bots read revealed()
				e.set_revealed(true)
	for i in range(_seen.size() - 1, -1, -1):
		if not is_instance_valid(_seen[i]) or not now.has(_seen[i]):
			if is_instance_valid(_seen[i]):
				if player.team == 0:
					_seen[i].set_revealed(false)
			_seen.remove_at(i)


func _finish() -> void:
	for e in _seen:
		if is_instance_valid(e) and player.team == 0:
			e.set_revealed(false)
	_seen.clear()


func gauge() -> Dictionary:
	return {"label": "Scan", "value": time_left / 6.0, "text": Localization.f("%d found", _seen.size()), "color": Color("4dff7c")} if active else {}


func _exit_tree() -> void:
	_finish()
