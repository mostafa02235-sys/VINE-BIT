class_name AICombat
extends RefCounted
## Inside a fight: where to stand, when to hide, when to pull the trigger. Movement choices run as a
## behaviour tree with every decision; the trigger is handled every tick.

var bot: AIController
var tree := AIBehaviorTree.new()
var spot: AICoverSystem.Spot
var hiding := false
var firing := false
var _swinging := 0.0
var _rest_until := 0.0
var _phase_until := 0.0
var _wants_cover := false
var _cover_roll := -10.0
var _next_step := 0.0
var _strafe := 1.0
var _flank_until := -10.0
var _flank_rest := 0.0
var _bow_since := 0.0
var _charge_goal := 1.0
var _jump_rest := 0.0


func _init(owner: AIController) -> void:
	bot = owner
	tree.root = tree.selector([
		tree.leaf("reload in cover", _reload_in_cover),
		tree.leaf("peek from cover", _fight_from_cover),
		tree.leaf("flank", _flank),
		tree.leaf("close in", _close_in),
		tree.leaf("back off", _back_off),
		tree.leaf("strafe", _sidestep),
	])


func magazine() -> MagazineWeapon:
	return bot.hero.abilities.primary as MagazineWeapon


func reloading() -> bool:
	var m := magazine()
	return m != null and m.is_recharging()


# ------------------------------------------------------------------ positions, once per decision
func plan() -> void:
	bot.want_crouch = false
	bot.want_sprint = false
	var now := bot.now()
	if now - _cover_roll > 3.5:
		_cover_roll = now
		var wish := bot.difficulty.cover * (1.25 - bot.personality.aggression * 0.75)
		if bot.hero.hero.weapon == "blades":
			wish *= 0.25
		_wants_cover = bot.rng.randf() < wish
	tree.run()


func _reload_in_cover() -> bool:
	var m := magazine()
	if m == null or not m.is_recharging() or m.recharge_left < 0.5:
		return false
	if bot.rng.randf() > bot.difficulty.cover + 0.1 and spot == null:
		return false
	return _go_hide()


func _go_hide() -> bool:
	if spot == null or bot.director.cover.compromised(spot, bot):
		_take_spot(bot.director.cover.find(bot, 12.0, true))
	if spot == null:
		return false
	hiding = true
	bot.nav.go(spot.pos, 0.5)
	if bot.nav.arrived:
		bot.want_crouch = true
	return true


func _take_spot(s: AICoverSystem.Spot) -> void:
	if spot and spot.user == bot:
		spot.user = null
	spot = s
	if s:
		s.user = bot
		_phase_until = 0.0


func leave_cover() -> void:
	_take_spot(null)
	hiding = false


## Hide, step out, shoot, hide again. Low cover: crouch and stand up; high cover: step sideways.
func _fight_from_cover() -> bool:
	var t := bot.targets.current
	if not _wants_cover or t == null:
		if spot:
			leave_cover()
		return false
	var now := bot.now()
	if spot and (bot.director.cover.compromised(spot, bot) or spot.pos.distance_to(t.pos) > bot.strategy.ranges().z):
		leave_cover()
	if spot == null:
		_take_spot(bot.director.cover.find(bot, 18.0, false))
		if spot == null:
			_wants_cover = false
			return false
	if spot.pos.distance_to(bot.hero.global_position) > 2.6:
		bot.nav.go(spot.pos, 0.6)
		bot.want_sprint = spot.pos.distance_to(bot.hero.global_position) > 7.0
		return true
	if now > _phase_until:
		hiding = not hiding
		if reloading():
			hiding = true
		_phase_until = now + (bot.rng.randf_range(0.5, 1.3) * (0.6 + bot.personality.patience) if hiding else bot.rng.randf_range(1.4, 2.8))
	if not hiding and bot.memory.recent_damage(now, 0.7) > bot.hero.health.max_health * 0.14:
		hiding = true
		_phase_until = now + bot.rng.randf_range(0.7, 1.4)
	if hiding:
		bot.nav.go(spot.pos, 0.4)
		bot.want_crouch = bot.nav.arrived or AINavigation.flat(spot.pos - bot.hero.global_position) < 0.8
		return true
	if spot.protects(t.pos, true):
		# tall cover: one step to the side that opens the view
		if not t.visible:
			var to := t.pos - spot.pos
			to.y = 0
			var side := to.normalized().cross(Vector3.UP)
			for k: float in [_strafe, -_strafe]:
				var p := bot.director.walkable(spot.pos, spot.pos + side * 1.9 * k)
				if p != Vector3.INF and bot.director.clear_line(p + Vector3.UP * 1.5, t.pos + Vector3.UP * 1.4):
					_strafe = k
					bot.nav.step_to(p)
					return true
			leave_cover()
			return false
	return true


## Round the side while team-mates keep the target busy.
func _flank() -> bool:
	var now := bot.now()
	var t := bot.targets.current
	if t == null or bot.hero.hero.id == "hawk":
		return false
	if now < _flank_until and not bot.nav.arrived and not bot.nav.failed:
		bot.want_sprint = not t.visible or t.pos.distance_to(bot.hero.global_position) > 22.0
		return t.pos.distance_to(bot.hero.global_position) > 7.0
	if now < _flank_rest:
		return false
	_flank_rest = now + bot.rng.randf_range(5.0, 9.0)
	var chance := bot.difficulty.flank * bot.personality.flanking * (1.5 if bot.role == "Flanker" else 0.8)
	var dist := t.pos.distance_to(bot.hero.global_position)
	if bot.rng.randf() > chance or dist < 10.0 or dist > 45.0 or bot.threat.pressure > 0.8:
		return false
	var to := bot.hero.global_position - t.pos
	to.y = 0
	var side := 1.0 if bot.rng.randf() < 0.5 else -1.0
	for k: float in [side, -side]:
		var p := bot.director.snap(t.pos + to.normalized().rotated(Vector3.UP, k * bot.rng.randf_range(1.2, 1.9)) * clampf(dist * 0.7, 8.0, 18.0))
		if absf(p.y - t.pos.y) < 4.0:
			_flank_until = now + 7.0
			leave_cover()
			bot.nav.go(p, 2.0)
			return true
	return false


func _close_in() -> bool:
	var t := bot.targets.current
	if t == null:
		return false
	var r := bot.strategy.ranges()
	var dist := t.pos.distance_to(bot.hero.global_position)
	if bot.hero.hero.weapon == "blades" and r.y < 5.0:
		if dist < 2.4 and t.visible:
			return false
		var aim_at := t.pos + (t.velocity * 0.35 if t.visible else Vector3.ZERO)
		bot.nav.go(bot.director.snap(aim_at), 1.3)
		bot.want_sprint = dist > 6.0
		return true
	if dist > r.z or (not t.visible and dist > r.x):
		bot.nav.go(t.pos, maxf(r.y * 0.8, 2.0) if t.visible else 2.0)
		bot.want_sprint = dist > r.z * 1.2
		return true
	# a little nearer with confidence, a little further under pressure
	if dist > r.y * lerpf(1.55, 1.15, bot.personality.aggression) and bot.threat.pressure < 0.7:
		_approach(t, 1.0)
		return true
	return false


func _approach(t: AIMemory.Track, sign_: float) -> void:
	var now := bot.now()
	if now < _next_step and bot.nav.local_goal != Vector3.INF:
		return
	_next_step = now + bot.rng.randf_range(0.5, 1.1)
	var me := bot.hero.global_position
	var to := (t.pos - me) * sign_
	to.y = 0
	if bot.rng.randf() < 0.4:
		_strafe = -_strafe
	for a: float in [0.55 * _strafe, -0.55 * _strafe, 1.1 * _strafe, -1.1 * _strafe]:
		var p := bot.director.walkable(me, me + to.normalized().rotated(Vector3.UP, a) * bot.rng.randf_range(2.6, 4.6))
		if p != Vector3.INF:
			bot.nav.step_to(p)
			return


func _back_off() -> bool:
	var t := bot.targets.current
	if t == null or not t.visible:
		return false
	var dist := t.pos.distance_to(bot.hero.global_position)
	var r := bot.strategy.ranges()
	var melee: bool = t.who.hero.weapon == "blades" and bot.hero.hero.weapon != "blades"
	if dist < (maxf(r.x, 9.0) if melee else r.x):
		_approach(t, -1.0)
		return true
	return false


## Irregular sidesteps, sometimes a pause, seldom a jump.
func _sidestep() -> bool:
	var t := bot.targets.current
	if t == null:
		return false
	var now := bot.now()
	if now < _next_step:
		return true
	var me := bot.hero.global_position
	var to := t.pos - me
	to.y = 0
	_next_step = now + bot.rng.randf_range(0.45, 1.25)
	if bot.rng.randf() > 0.45 + bot.difficulty.dodge * 0.55:
		return true # stands still for a moment
	if bot.rng.randf() < 0.48:
		_strafe = -_strafe
	var side := to.normalized().cross(Vector3.UP) * _strafe
	for k: float in [1.0, -1.0]:
		var d := (side * k + to.normalized() * bot.rng.randf_range(-0.35, 0.35)).normalized()
		var p := bot.director.walkable(me, me + d * bot.rng.randf_range(1.6, 4.4))
		if p != Vector3.INF:
			_strafe *= k
			bot.nav.step_to(p)
			break
	if bot.memory.recent_damage(now, 0.8) > 0.0 and now > _jump_rest and bot.rng.randf() < bot.difficulty.dodge * 0.16:
		_jump_rest = now + bot.rng.randf_range(3.0, 7.0)
		bot.hero.input.press_jump()
	return true


# ------------------------------------------------------------------ trigger, every tick
func fire(delta: float) -> void:
	var input := bot.hero.input
	var t := bot.targets.current
	var was := firing
	firing = false
	input.fire = false
	if bot.busy_hands():
		return
	if t == null:
		_idle_hands()
		return
	var dist := t.pos.distance_to(bot.hero.global_position)
	var shielded: bool = t.visible and t.who.health.invulnerable
	# view must be on the body: generous for beginners, tight for experts
	var tolerance := rad_to_deg(atan(0.6 / maxf(dist, 1.0))) * lerpf(2.4, 1.35, bot.difficulty.level / 4.0) + 0.6
	if was:
		tolerance *= 1.8
	var recent := t.visible or t.age(bot.now()) < 0.35
	match bot.hero.hero.weapon:
		"bow":
			_bow(t, dist, tolerance, shielded, delta)
			return
		"blades":
			if t.visible and dist < 3.3 + t.who.body_radius and bot.aim.off < 55.0:
				firing = true
			elif bot.strategy.ranges().y > 5.0 and t.visible and dist < 55.0 and bot.aim.off < tolerance * 2.0:
				firing = true # energy blades
			firing = firing and _swing_rhythm(delta)
		_:
			if recent and bot.aim.off < tolerance and dist < bot.strategy.ranges().z * 1.3:
				firing = true
			if not t.visible and not recent:
				_idle_hands()
	if shielded or not _lane_clear(dist):
		firing = false
	input.fire = firing


## Nobody swings without a break: beginners stop after a combo and look what happened, experts hardly pause.
func _swing_rhythm(delta: float) -> bool:
	var skill := bot.difficulty.level / 4.0
	if bot.now() < _rest_until:
		return false
	_swinging += delta
	if _swinging > lerpf(0.9, 3.2, skill):
		_swinging = 0.0
		_rest_until = bot.now() + lerpf(1.3, 0.15, sqrt(skill)) * bot.rng.randf_range(0.7, 1.3)
	return true


func _bow(t: AIMemory.Track, dist: float, tolerance: float, shielded: bool, delta: float) -> void:
	var b := bot.hero.abilities.primary as EnergyBow
	if not b.drawing:
		_bow_since = 0.0
		if (t.visible or t.age(bot.now()) < 2.0) and not shielded and dist < bot.strategy.ranges().z * 1.2:
			# quick half draws up close, full draws at range
			_charge_goal = bot.rng.randf_range(0.45, 0.8) if dist < 11.0 else bot.rng.randf_range(0.93, 1.0)
			bot.hero.input.fire = true
			firing = true
		return
	_bow_since += delta
	var loose := t.visible and b.charge >= _charge_goal and _steady(dist, tolerance) and not shielded and _lane_clear(dist)
	if bot.rng.randf() < 0.012 * (1.0 - bot.difficulty.level / 5.0) and b.charge > 0.5:
		loose = true # nervous finger
	if _bow_since > 3.5 and t.visible:
		loose = true
	if _bow_since > 7.0:
		loose = true
	firing = not loose
	bot.hero.input.fire = firing
	if loose and bot.strategy is HawkStrategy:
		(bot.strategy as HawkStrategy).shots_here += 1


## Trained archers let go only when the arrow really points at the body; beginners when it feels right.
func _steady(dist: float, tolerance: float) -> bool:
	if bot.difficulty.level < 1.5 or _bow_since > 2.4:
		return bot.aim.off < tolerance * 0.9
	return bot.aim.true_off() < rad_to_deg(atan(0.36 / maxf(dist, 1.0))) * lerpf(2.2, 1.0, (bot.difficulty.level - 1.0) / 3.0)


## With friendly fire on, a team-mate in the line of fire stops the trigger.
func _lane_clear(dist: float) -> bool:
	if not Combat.friendly_fire:
		return true
	var eye := bot.hero.head_position()
	var d := -bot.hero.rig.look_basis().z
	for a: Node3D in bot.director.allies_of(bot.hero):
		var to: Vector3 = a.center() - eye
		var along := to.dot(d)
		if along > 0.0 and along < dist and (to - d * along).length() < 0.9:
			return false
	return true


## Nothing to shoot at: fill the magazine.
func _idle_hands() -> void:
	var m := magazine()
	if m and not m.is_recharging() and m.ammo < m.max_ammo * 0.65 and bot.rng.randf() < 0.03:
		bot.hero.input.press_recharge()


func reset() -> void:
	leave_cover()
	firing = false
	_flank_until = -10.0
	_wants_cover = false
