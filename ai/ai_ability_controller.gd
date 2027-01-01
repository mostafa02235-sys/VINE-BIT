class_name AIAbilityController
extends RefCounted
## Asks the hero strategy what would help now, then carries it out like a player: turn first,
## press the button when the view is right, forget it when the moment has passed.

var bot: AIController
var plan := {} ## {slot, mode, point, dir, until, why}
var last := "" ## last decision, for the debug overlay
var uses := [0, 0, 0]
var _rest := 0.0


func _init(owner: AIController) -> void:
	bot = owner


func ready(slot: int) -> bool:
	return bot.hero.abilities.slots[slot].can_activate()


func decide() -> void:
	if not plan.is_empty() or _rest > bot.now() or bot.busy_hands():
		return
	var best := {}
	for o: Dictionary in bot.strategy.options():
		if not ready(o.slot):
			continue
		var s: float = o.score
		if o.slot == 2:
			if not bot.team.may_ultimate(bot):
				continue
			# weak players waste ultimates, strong ones wait for the right moment
			s = lerpf(s + bot.rng.randf_range(-0.1, 0.45), s, bot.difficulty.ultimate)
		else:
			s *= lerpf(0.75, 1.15, bot.personality.abilities)
		if s > float(best.get("score", 0.55)):
			best = o
			best.score = s
	if best.is_empty():
		return
	if bot.rng.randf() > bot.difficulty.ability:
		_rest = bot.now() + bot.rng.randf_range(0.5, 1.4) # did not think of it in time
		return
	plan = best
	plan.until = bot.now() + float(best.get("time", 1.1))
	last = "%s: %s" % [bot.hero.abilities.slots[plan.slot].data.display_name, plan.why]


## Every tick while something is planned. Returns true while the plan controls the view.
func tick() -> bool:
	if plan.is_empty():
		return false
	if bot.now() > plan.until or not ready(plan.slot):
		plan = {}
		return false
	match plan.mode:
		"self":
			_press()
			return false
		"dir":
			bot.dash_direction = plan.dir
			_press()
			return false
		"point":
			bot.aim.at_point(plan.point)
			if bot.aim.off < float(plan.get("tolerance", 3.5)):
				_press()
			return true
		"target":
			var t := bot.targets.current
			if t == null or not t.visible:
				plan = {}
				return false
			var speed: float = plan.get("speed", 0.0)
			var p: Vector3 = t.who.center()
			if speed > 0.0:
				p += t.velocity * bot.difficulty.lead * bot.hero.center().distance_to(p) / speed
			bot.aim.at_point(p)
			if bot.aim.off < float(plan.get("tolerance", 5.0)):
				_press()
			return true
	return false


func _press() -> void:
	bot.hero.input.press_ability(plan.slot)
	uses[plan.slot] += 1
	if plan.slot == 2:
		bot.team.ultimate_started(bot)
	_rest = bot.now() + bot.rng.randf_range(0.35, 0.9)
	plan = {}


func reset() -> void:
	plan = {}
	_rest = 0.0
