class_name AIAim
extends RefCounted
## Turns the view like a hand would: limited speed, smooth start and stop, a wandering error that
## shrinks while the bot stays on a target and grows with distance, speed and surprise.

var bot: AIController
var error := Vector2.ZERO ## degrees: yaw, pitch
var goal_yaw := 0.0
var goal_pitch := 0.0
var off := 180.0 ## degrees between view and goal, without the deliberate error
var tracking := false
var _speed := Vector2.ZERO ## radians per second
var _on := 0.0
var _drift := Vector2.ZERO
var _head := false
var _next_drift := 0.0
var _last_goal := Vector2.ZERO
var _sweep := Vector2.ZERO ## how fast the target moves across the view, radians per second


func _init(owner: AIController) -> void:
	bot = owner


func new_target() -> void:
	_on = 0.0
	_head = bot.rng.randf() < bot.difficulty.head * (1.4 if bot.hero.hero.weapon == "bow" else 0.35)
	_kick(1.7)


func _kick(k: float) -> void:
	var s := bot.difficulty.aim_error * k
	_drift = Vector2(bot.rng.randfn(0.0, s), bot.rng.randfn(0.0, s * 0.55))


## Where to shoot so that the projectile meets a visible, moving target.
func solution(t: AIMemory.Track) -> Vector3:
	var who := t.who
	var goal: Vector3 = (who.head_position() if _head and t.exposure > 0.3 else who.center()) if t.visible else t.guess(bot.now()) + Vector3.UP * 1.1
	if t.visible and t.exposure < 0.4:
		goal = who.head_position() - Vector3.UP * 0.1 # only the head shows
	var w := bot.strategy.weapon()
	if w.speed <= 0.0:
		return goal
	var from := bot.hero.muzzle_position()
	var v: Vector3 = t.velocity if t.visible else Vector3.ZERO
	v.y *= 0.35
	v *= bot.difficulty.lead
	var time := from.distance_to(goal) / float(w.speed)
	for i in 2:
		time = from.distance_to(goal + v * time) / float(w.speed)
	return goal + v * time + Vector3.UP * 0.5 * float(w.gravity) * time * time


func at_point(p: Vector3) -> void:
	var rig := bot.hero.rig as BotRig
	var d := p - rig.eye()
	if d.length() > 0.3:
		goal_yaw = atan2(-d.x, -d.z)
		goal_pitch = asin(clampf(d.normalized().y, -1.0, 1.0))


func at_direction(d: Vector3) -> void:
	if Vector2(d.x, d.z).length() > 0.05:
		goal_yaw = atan2(-d.x, -d.z)
		goal_pitch = clampf(atan2(d.y, Vector2(d.x, d.z).length()), -0.5, 0.5)


func update(delta: float, fighting: bool) -> void:
	tracking = fighting
	var d := bot.difficulty
	var rig := bot.hero.rig
	if fighting:
		var t := bot.targets.current
		_on += delta if t and t.visible else -delta * 0.5
		_on = clampf(_on, 0.0, 6.0)
		var dist := t.pos.distance_to(bot.hero.global_position) if t else 20.0
		var mine := Vector2(bot.hero.velocity.x, bot.hero.velocity.z).length()
		var theirs := Vector2(t.velocity.x, t.velocity.z).length() if t else 0.0
		var size := d.aim_error * bot.personality.accuracy
		size *= 0.75 + dist / 75.0
		size *= 1.0 + mine * 0.035 + theirs * 0.045 + (0.5 if not bot.hero.is_on_floor() else 0.0)
		size *= 1.0 + 1.5 * exp(-_on * d.settle * 0.5)
		if bot.hero.hero.weapon == "bow":
			size *= lerpf(1.0, 0.45, (bot.hero.abilities.primary as EnergyBow).charge) # a drawn bow is held steady
		size *= 1.0 + bot.threat.pressure * 0.22 * (1.2 - bot.personality.confidence)
		_next_drift -= delta
		if _next_drift <= 0.0:
			_next_drift = bot.rng.randf_range(0.16, 0.42)
			_drift = Vector2(bot.rng.randfn(0.0, size), bot.rng.randfn(0.0, size * 0.5))
		error = error.lerp(_drift, 1.0 - exp(-7.0 * delta))
	else:
		_on = 0.0
		error = error.lerp(Vector2.ZERO, 1.0 - exp(-3.0 * delta))
	var want := Vector2(angle_difference(rig.yaw, goal_yaw), goal_pitch - rig.pitch)
	off = rad_to_deg(Vector2(want.x * cos(goal_pitch), want.y).length())
	want += Vector2(deg_to_rad(error.x), deg_to_rad(error.y))
	# critically damped: fast when far off, slows down before it arrives
	var top := deg_to_rad(d.turn_speed if fighting else d.turn_speed * 0.55)
	var gain := lerpf(8.0, 17.0, d.level / 4.0) if fighting else 6.0
	# following a moving target: skilled players move with it, beginners trail behind
	var moved := Vector2(angle_difference(_last_goal.x, goal_yaw), goal_pitch - _last_goal.y) / maxf(delta, 0.001)
	_last_goal = Vector2(goal_yaw, goal_pitch)
	_sweep = _sweep.lerp(moved.limit_length(3.0), 1.0 - exp(-lerpf(4.0, 14.0, d.level / 4.0) * delta)) if fighting else Vector2.ZERO
	var speed := (want * gain + _sweep * lerpf(0.25, 1.0, d.level / 4.0)).limit_length(top)
	_speed = _speed.move_toward(speed, top * 9.0 * delta)
	rig.yaw = wrapf(rig.yaw + _speed.x * delta, -PI, PI)
	rig.pitch = clampf(rig.pitch + _speed.y * delta, CameraRig.PITCH_MIN, CameraRig.PITCH_MAX)
	rig.last_look = Vector2.ZERO


## What an archer feels at full draw: how far the arrow really points off, including the error.
func true_off() -> float:
	return Vector2(wrapf(rad_to_deg(angle_difference(bot.hero.rig.yaw, goal_yaw)), -180.0, 180.0) * cos(goal_pitch), rad_to_deg(goal_pitch - bot.hero.rig.pitch)).length()


func reset() -> void:
	error = Vector2.ZERO
	_speed = Vector2.ZERO
	_on = 0.0
