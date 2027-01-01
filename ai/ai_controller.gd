class_name AIController
extends RefCounted
## One bot. Three layers: a state (calm, fighting, surviving), goals chosen by score, and the parts
## that carry them out (navigation, combat, abilities, aim). Everything ends in PlayerInput –
## exactly the frame a human or a network client fills in.

const STATES := {"engage": "Combat", "cover": "Combat", "hunt": "Combat", "retreat": "Survival", "support": "Combat", "reposition": "Tactical", "investigate": "Alert", "regroup": "Alert", "order": "Alert", "advance": "Calm"}

var director: AIDirector
var hero: Player
var difficulty: AIDifficulty
var personality: AIPersonality
var team: AITeamCoordinator
var strategy: AIHeroStrategy
var rng := RandomNumberGenerator.new()
var memory := AIMemory.new()
var senses: AIPerception
var threat: AIThreatAssessment
var targets: AITargetSelection
var aim: AIAim
var nav: AINavigation
var combat: AICombat
var abilities: AIAbilityController
var goal := ""
var role := "Frontline"
var leading := false
var obeys := false ## follows the human player's current order
var want_crouch := false
var want_sprint := false
var dash_direction := Vector3.ZERO
var cost := 0.0 ## microseconds per decision, smoothed
var reacquired := 0 ## times a lost enemy was found again by searching
var _next := 0.0
var _last_think := 0.0
var _next_look := 0.0
var _last_look := 0.0
var _goal_since := 0.0
var _alive := false
var _look := Vector3.INF
var _glance := 0.0
var _glance_until := 0.0
var _offset := Vector3.ZERO
var _wait_until := 0.0
var _search: Array[Vector3] = []
var _searching: Node3D
var _retreat_rest := -10.0
var _retreat_point := Vector3.INF


func setup(d: AIDirector, body: Player, level: AIDifficulty, temper: AIPersonality, rng_seed: int) -> void:
	director = d
	hero = body
	difficulty = level
	personality = temper
	rng.seed = rng_seed
	team = d.team(body.team)
	team.members.append(self)
	senses = AIPerception.new(self)
	threat = AIThreatAssessment.new(self)
	targets = AITargetSelection.new(self)
	aim = AIAim.new(self)
	nav = AINavigation.new(self)
	combat = AICombat.new(self)
	abilities = AIAbilityController.new(self)
	strategy = AIHeroStrategy.make(self)
	_next = rng.randf() * difficulty.think # spreads the bots over the frames
	hero.health.damaged.connect(_on_damaged)


func now() -> float:
	return director.clock


## Eyes work faster than decisions: every tenth of a second, less often far away from the action.
func look_around() -> void:
	if now() < _next_look or not hero.health.is_alive():
		return
	senses.scan(minf(now() - _last_look, 0.5))
	_last_look = now()
	_next_look = now() + 0.1 * rng.randf_range(0.9, 1.1) / director.urgency(self)


func due() -> bool:
	return hero.health.is_alive() and now() >= _next


func busy_hands() -> bool:
	for s in hero.abilities.slots:
		if s is Deflect and s.active:
			return true
	return false


## An order or a surprise: think again at the next opportunity.
func reconsider() -> void:
	_next = minf(_next, now() + 0.05)


func _on_damaged(amount: float, from: Vector3) -> void:
	senses.felt(from, amount)
	if goal in ["advance", "investigate", "regroup"]:
		# surprised: takes a reaction before anything changes
		_next = minf(_next, now() + difficulty.reaction_min)


# ------------------------------------------------------------------ decisions
func think() -> void:
	_last_think = now()
	_next = now() + difficulty.think * rng.randf_range(0.85, 1.2) / director.urgency(self)
	threat.update()
	targets.update()
	_choose_goal()
	_look = Vector3.INF
	want_crouch = false
	want_sprint = false
	match goal:
		"engage": combat.plan()
		"cover": _do_cover()
		"retreat": _do_retreat()
		"hunt": _do_hunt()
		"investigate": _do_investigate()
		"support": _do_support()
		"reposition": _do_reposition()
		"regroup": _do_regroup()
		"order": _do_order()
		_: _do_advance()
	abilities.decide()


func scores() -> Dictionary:
	var t := targets.current
	var seen := targets.visible()
	var s := {"advance": 0.25}
	if t:
		var age := t.age(now())
		if seen:
			s.engage = 0.58 + personality.aggression * 0.22 + (1.0 - t.health) * 0.12
			if threat.pressure > 0.45 and memory.recent_damage(now(), 1.5) > 0.0:
				s.cover = 0.30 + difficulty.cover * threat.pressure * 0.45 + (1.0 - personality.risk) * 0.15 - (0.35 if hero.hero.weapon == "blades" else 0.0)
		elif age < 1.3 and t.source == "sight":
			s.engage = 0.52
		if not seen and age < difficulty.memory and t.source != "sound":
			s.hunt = 0.40 + personality.aggression * 0.22 - (1.0 - personality.risk) * 0.10 - age * 0.015
	var hp := hero.health.ratio()
	if hp < 0.30 + (1.0 - personality.risk) * 0.20 and threat.pressure > 0.5 and now() > _retreat_rest:
		s.retreat = 0.50 + threat.pressure * 0.35 - personality.confidence * 0.15 + maxf(threat.outnumbered, 0.0) * 0.06
	elif goal == "retreat" and now() - _goal_since < 4.0:
		s.retreat = 0.72
	if memory.noise != Vector3.INF and not seen:
		s.investigate = 0.26 + memory.noise_weight * 0.14 * (0.6 + personality.aggression * 0.6)
	if difficulty.teamwork > 0.3:
		var friend := team.in_trouble(self)
		if friend:
			s.support = 0.34 + personality.teamwork * difficulty.teamwork * 0.40 - (0.2 if seen else 0.0)
	if hero.hero.id == "hawk":
		s.reposition = 0.30 + (0.28 if goal == "reposition" and not nav.arrived else 0.0)
	if team.regroup and hero.global_position.distance_to(team.center) > 14.0 and not seen:
		s.regroup = 0.25 + personality.teamwork * difficulty.teamwork * 0.4
	if obeys and team.order != "":
		var near := hero.global_position.distance_to(team.order_point) < 10.0
		s.order = {"retreat": 1.05, "follow": 0.66, "group": 0.66, "help": 0.72, "enemy": 0.56, "attack": 0.50, "defend": 0.62}.get(team.order, 0.5)
		if seen and near and team.order != "retreat":
			s.order -= 0.15
	elif team.order == "":
		obeys = false
	return s


func _choose_goal() -> void:
	var s := scores()
	var best := "advance"
	var best_v := -INF
	var second := ""
	for g: String in s:
		var v: float = s[g] + strategy.goal_bonus(g) + (0.10 if g == goal else 0.0) + rng.randf_range(-0.03, 0.03)
		if v > best_v:
			second = best
			best = g
			best_v = v
	# now and then the wrong call, more often for weak players
	if second != "" and second != best and best != "order" and rng.randf() < difficulty.mistake * 0.35:
		best = second
	if best != goal:
		_enter(best)


func _enter(g: String) -> void:
	if goal == "retreat":
		_retreat_rest = now() + 9.0
	goal = g
	_goal_since = now()
	nav.stop()
	if not g in ["engage", "cover"]:
		combat.leave_cover()
	match g:
		"hunt": _plan_search()
		"retreat": _retreat_point = Vector3.INF
		"advance": _new_offset()
		"reposition":
			if strategy is HawkStrategy:
				(strategy as HawkStrategy).choose_spot()


func _do_cover() -> void:
	if not combat._go_hide():
		combat.plan()
		return
	if nav.arrived and now() - _goal_since > 1.2 + personality.patience and not combat.reloading():
		_enter("engage")


func _do_retreat() -> void:
	if _retreat_point == Vector3.INF or nav.failed:
		var s := director.cover.find(self, 34.0, true)
		if s:
			_retreat_point = s.pos
		else:
			var d := strategy.escape(16.0)
			if d == Vector3.ZERO:
				d = (team.center - hero.global_position).normalized()
			_retreat_point = director.snap(hero.global_position + d * 18.0)
	nav.go(_retreat_point, 1.0)
	want_sprint = true
	if nav.arrived:
		want_crouch = true
		if targets.visible() or (now() - _goal_since > 5.0 and not hero.abilities.passive is EnergyRecovery):
			_retreat_rest = now() + 9.0
			_enter("engage" if targets.visible() else "advance")
		elif hero.abilities.passive is EnergyRecovery and hero.health.ratio() > 0.85:
			_enter("advance")


## Places an enemy may have gone to: along its last direction first, then around.
func _plan_search() -> void:
	_search.clear()
	var t := targets.current
	if t == null:
		return
	_searching = t.who
	var p := t.guess(now())
	_search.append(director.snap(p))
	var run := t.velocity
	run.y = 0
	var options := []
	for s in director.cover.around(p, 16.0):
		if s.pos.distance_to(p) < 4.0 or memory.was_checked(s.pos):
			continue
		var score := rng.randf() * 0.5
		if run.length() > 1.0:
			score += run.normalized().dot((s.pos - p).normalized())
		options.append([score, s.pos])
	options.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for i in mini(1 + roundi(difficulty.level * 0.6), options.size()):
		_search.append(options[i][1])


func _do_hunt() -> void:
	if targets.current and targets.current.age(now()) < 0.5 and not _search.is_empty():
		_search[0] = director.snap(targets.current.guess(now()))
	if _search.is_empty():
		if targets.current:
			memory.tracks.erase(targets.current.who)
			targets.clear()
		_enter("advance")
		return
	nav.go(_search[0], 1.8)
	want_sprint = nav.remaining > 14.0 and personality.aggression > 0.4
	if targets.current and hero.global_position.distance_to(_search[0]) < 18.0:
		_look = _search[0] + Vector3.UP * 1.3
	if nav.arrived or nav.failed:
		memory.mark_checked(_search[0], now())
		_search.pop_front()


func _do_investigate() -> void:
	if memory.noise == Vector3.INF:
		_enter("advance")
		return
	nav.go(director.snap(memory.noise), 3.0)
	want_sprint = nav.remaining > 25.0
	if nav.remaining < 16.0:
		_look = memory.noise + Vector3.UP * 1.3
	if nav.arrived or nav.failed:
		memory.mark_checked(memory.noise, now())
		memory.noise = Vector3.INF
		memory.noise_weight = 0.0
		_wait_until = now() + rng.randf_range(0.5, 1.5)


func _do_support() -> void:
	var friend := team.in_trouble(self)
	if friend == null:
		_enter("advance")
		return
	var p := friend.global_position
	var t := targets.current
	if t and hero.hero.id == "nova":
		p += (t.pos - p).normalized() * 3.0 # stand in front
	else:
		p += (hero.global_position - p).normalized() * 3.0
	nav.go(director.snap(p), 2.0)
	want_sprint = nav.remaining > 8.0
	if nav.arrived and t:
		combat.plan()


func _do_reposition() -> void:
	var h := strategy as HawkStrategy
	if h == null or h.spot == Vector3.INF or nav.failed:
		if h:
			h.choose_spot()
		if h == null or h.spot == Vector3.INF:
			_do_advance()
			return
	nav.go(h.spot, 1.3)
	want_sprint = not targets.visible()
	if nav.arrived:
		if targets.visible():
			_enter("engage")
		else:
			_scan_around()
			want_crouch = personality.patience > 0.6


func _do_regroup() -> void:
	nav.go(director.snap(team.center), 5.0)
	want_sprint = true
	if nav.arrived:
		_scan_around()


func _do_order() -> void:
	var p := team.order_point
	match team.order:
		"follow", "help":
			if is_instance_valid(team.human):
				p = team.human.global_position
				team.order_point = p
			p += _offset.limit_length(5.0)
			nav.go(director.snap(p), 2.5)
		"group":
			p += _offset.limit_length(4.0)
			nav.go(director.snap(p), 2.5)
		"retreat":
			if is_instance_valid(team.human):
				p = team.human.global_position
			if _retreat_point == Vector3.INF or nav.failed:
				var s := director.cover.find(self, 30.0, true)
				_retreat_point = s.pos if s else director.snap(hero.global_position + strategy.escape(16.0) * 16.0)
			nav.go(_retreat_point, 1.5)
		"defend":
			p += _offset.limit_length(7.0)
			nav.go(director.snap(p), 2.0)
			want_crouch = nav.arrived and personality.patience > 0.5
		_:
			p += _offset.limit_length(6.0)
			nav.go(director.snap(p), 4.0)
	want_sprint = nav.remaining > 9.0
	if nav.arrived:
		_scan_around()
		if team.order in ["enemy", "attack", "ping"]:
			obeys = false
	if nav.failed:
		_new_offset()


func _do_advance() -> void:
	if now() < _wait_until:
		nav.stop()
		_scan_around()
		return
	var p := team.destination(self)
	if p == Vector3.ZERO:
		return
	nav.go(director.snap(p + _offset), 3.0)
	want_sprint = nav.remaining > 10.0 and (personality.patience < 0.7 or nav.remaining > 30.0)
	if nav.arrived:
		_scan_around()
		if rng.randf() < 0.10:
			_new_offset()
			_wait_until = now() + rng.randf_range(0.3, 1.6) * personality.patience
	elif nav.failed:
		_new_offset()


func _new_offset() -> void:
	var a := rng.randf() * TAU
	_offset = Vector3(sin(a), 0, cos(a)) * rng.randf_range(2.0, 9.0)


## Standing guard: look somewhere new every second or two.
func _scan_around() -> void:
	if now() > _glance_until:
		_glance_until = now() + rng.randf_range(0.9, 2.2)
		_glance = rng.randf() * TAU
		if memory.noise != Vector3.INF:
			var d := memory.noise - hero.global_position
			_glance = atan2(d.x, d.z) + rng.randf_range(-0.4, 0.4)
	_look = hero.head_position() + Vector3(sin(_glance), -0.03, cos(_glance)) * 10.0


# ------------------------------------------------------------------ every physics tick
func drive(delta: float, active: bool) -> void:
	var input := hero.input
	if not hero.health.is_alive():
		if _alive:
			_alive = false
			_reset()
		input.clear()
		return
	_alive = true
	if not active:
		input.clear()
		return
	nav.update(delta)
	var t := targets.current
	var running := goal in ["retreat", "order"] and want_sprint and (t == null or not t.visible or goal == "retreat")
	if running and goal == "retreat" and nav.remaining < 4.0:
		running = false
	var fighting := false
	if abilities.tick():
		fighting = true
	elif t and (t.visible or t.age(now()) < 0.7) and not running:
		var guided := hero.abilities.slots[2] as PerfectAim
		fighting = true
		aim.at_point(aim.solution(t))
		if guided and guided.active and guided.target:
			aim.off = 0.5 # the ultimate guides the bow
			aim.reset()
			fighting = false
			_apply_move(input, delta)
			combat.fire(delta)
			return
	elif _look != Vector3.INF:
		aim.at_point(_look)
	elif nav.direction != Vector3.ZERO:
		if now() > _glance_until:
			_glance_until = now() + rng.randf_range(1.2, 3.5)
			_glance = rng.randf_range(-0.55, 0.55) if rng.randf() < 0.45 and not want_sprint else 0.0
		aim.at_direction(nav.direction.rotated(Vector3.UP, _glance))
	aim.update(delta, fighting)
	_apply_move(input, delta)
	if running:
		input.fire = false
	else:
		combat.fire(delta)


func _apply_move(input: PlayerInput, delta: float) -> void:
	var dir := nav.direction
	if dash_direction != Vector3.ZERO: # a dash goes where the stick points at that moment
		var d := Basis(Vector3.UP, hero.rig.yaw).inverse() * dash_direction
		dash_direction = Vector3.ZERO
		input.move = Vector2(d.x, d.z).limit_length(1.0)
		return
	var local := Basis(Vector3.UP, hero.rig.yaw).inverse() * dir
	var want := Vector2(local.x, local.z).limit_length(1.0)
	# thumbs need a moment too
	input.move = input.move.move_toward(want, delta * 9.0) if dir != Vector3.ZERO else input.move.move_toward(Vector2.ZERO, delta * 12.0)
	if input.move.length() < 0.08:
		input.move = Vector2.ZERO
	input.crouch = want_crouch and dir.length() < 0.3
	input.sprint = want_sprint and local.z < -0.45


func _reset() -> void:
	memory.clear()
	senses.reset()
	targets.clear()
	aim.reset()
	nav.reset()
	combat.reset()
	abilities.reset()
	goal = ""
	obeys = false
	_search.clear()
	_wait_until = 0.0
	_retreat_rest = -10.0


## The parts point back at the controller; without this nothing would ever be freed.
func dispose() -> void:
	combat.reset()
	combat.tree.root = Callable()
	for part in ["senses", "threat", "targets", "aim", "nav", "combat", "abilities", "strategy", "team"]:
		set(part, null)


func state() -> String:
	return STATES.get(goal, "Calm")


func debug() -> Dictionary:
	var t := targets.current
	return {
		"state": state(), "goal": goal, "action": combat.tree.trace if goal == "engage" else goal, "role": role,
		"target": t.who.display_name if t and is_instance_valid(t.who) else "-", "visible": targets.visible(),
		"last": t.pos if t else Vector3.INF, "path": nav.path, "index": nav.index, "cover": combat.spot.pos if combat.spot else Vector3.INF,
		"ability": abilities.last, "pressure": threat.pressure, "ms": cost / 1000.0, "sight": difficulty.sight, "fov": difficulty.fov,
	}
