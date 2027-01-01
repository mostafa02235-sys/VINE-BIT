class_name EnergyBow
extends Ability
## HAWK primary: hold to draw (0.8 s), release to shoot. 40 damage uncharged, 100 full, 180 to the head.

var charge := 0.0
var drawing := false
var _rest := 0.0


func draw_time() -> float:
	return float(param("draw_time", 0.8)) / player.effects.factor("attack_speed")


func damage_for(c: float) -> float:
	return lerpf(param("min_damage", 40.0), param("damage", 100.0), c)


func speed_for(c: float) -> float:
	return lerpf(param("min_speed", 48.0), param("speed", 92.0), c)


func gravity() -> float:
	return param("gravity", 7.0)


func hold(delta: float) -> void:
	if _rest > 0.0 or not player.health.is_alive():
		return
	if not drawing:
		drawing = true
		charge = 0.0
		player.visual.fire("draw", "BowHold", player.visual.length_of("BowDraw") / draw_time())
		player.sound("bow_draw", -6, 0.0, 0.0, "")
	var before := charge
	charge = minf(charge + delta / draw_time(), 1.0)
	if before < 1.0 and charge >= 1.0:
		player.visual.freeze("draw")
		player.sound("bow_ready", -10, 0.0, 0.0, "")
		player.vibrate(12)


func release() -> void:
	if drawing:
		try_activate()


func _activate() -> bool:
	var c := charge
	player.launch("arrow", {
		"damage": damage_for(c), "speed": speed_for(c), "gravity": gravity(), "radius": 0.06,
		"head_multiplier": param("head_multiplier", 1.8),
	})
	_let_go()
	player.visual.fire("attack", "BowRelease", 1.4)
	player.sound("bow_release", lerpf(-9, -2, c), 0.05, 30.0, "shot")
	player.on_shot()
	return true


func _let_go() -> void:
	drawing = false
	charge = 0.0
	_rest = param("recover", 0.18)
	player.visual.stop("draw")


func _tick(delta: float) -> void:
	_rest = maxf(_rest - delta, 0.0)
	player.visual.bow_draw = move_toward(player.visual.bow_draw, charge if drawing else 0.0, delta * (4.0 if drawing else 14.0))


func reset() -> void:
	super()
	if drawing:
		_let_go()
