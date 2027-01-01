class_name AITargetSelection
extends RefCounted
## Chooses whom to fight. Changing target takes time, and the team's focus target gets a bonus.

var bot: AIController
var current: AIMemory.Track
var _since := 0.0
var _candidate: Node3D
var _candidate_time := 0.0


func _init(owner: AIController) -> void:
	bot = owner


func score(t: AIMemory.Track) -> float:
	var hero := bot.hero
	var dist := t.pos.distance_to(hero.global_position)
	var r := bot.strategy.ranges()
	var s := 1.0 - clampf(absf(dist - r.y) / maxf(r.z, 1.0), 0.0, 1.0) * 0.7
	if dist > r.z * 1.3:
		s -= 0.35
	s += (1.0 - t.health) * 0.55 # weak targets first
	s += bot.threat.of(t) * 0.35
	s += 0.45 if t.visible else -0.25
	s += bot.strategy.target_bonus(t)
	s += bot.team.focus_bonus(t.who) * bot.personality.teamwork * bot.difficulty.teamwork
	if t.visible and t.who.health.invulnerable:
		s -= 1.2 # spawn protection: pointless to shoot
	return s


func update() -> void:
	var now := bot.now()
	if current and (not is_instance_valid(current.who) or not bot.memory.tracks.has(current.who)):
		current = null
	var best: AIMemory.Track = null
	var best_s := -0.4
	for t in bot.memory.known(now, bot.difficulty.memory):
		if t.source == "sound" and t.error > 5.0:
			continue
		var s := score(t)
		if t == current:
			s += 0.30
		if s > best_s:
			best = t
			best_s = s
	if best == null:
		if current and not current.visible and current.age(now) > bot.difficulty.memory:
			current = null
		return
	if current == null:
		_take(best, now)
	elif best != current:
		if _candidate != best.who:
			_candidate = best.who
			_candidate_time = now
		# a better target must stay better for a moment before the bot swings round to it
		var delay := 0.15 + bot.difficulty.reaction_max * 0.6
		if now - _candidate_time > delay and now - _since > 0.5:
			_take(best, now)
	else:
		_candidate = null


func _take(t: AIMemory.Track, now: float) -> void:
	current = t
	_since = now
	_candidate = null
	bot.aim.new_target()


func visible() -> bool:
	return current != null and current.visible


func clear() -> void:
	current = null
	_candidate = null
