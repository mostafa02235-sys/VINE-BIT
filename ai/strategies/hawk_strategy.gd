class_name HawkStrategy
extends AIHeroStrategy
## Long-range marksman: high ground, distance, charged and led shots, leaves when someone gets close.

var spot := Vector3.INF ## sniping position in use
var spot_time := -100.0
var shots_here := 0


func base_ranges() -> Vector3: return Vector3(15, 36, 72)


func weapon() -> Dictionary:
	var bow := bot.hero.abilities.primary as EnergyBow
	return {"speed": bow.speed_for(maxf(bow.charge, 0.75)), "gravity": bow.gravity()}


func target_bonus(t: AIMemory.Track) -> float:
	var s := 0.0
	if bot.hero.global_position.y - t.pos.y > 5.0:
		s += 0.2 # High Ground
	if t.who.hero.weapon == "blades" and t.pos.distance_to(bot.hero.global_position) < 16.0:
		s += 0.5
	return s


func goal_bonus(goal: String) -> float:
	if goal == "reposition":
		if bot.now() - spot_time > 30.0:
			return 0.16 # a new place now and then, even in peace
		return 0.25 if shots_here >= 5 or nearest_visible() < 13.0 else 0.0
	return 0.0


## High place with a view of the fight, away from the enemies, not taken by another marksman.
func choose_spot() -> Vector3:
	var me := bot.hero.global_position
	var fight := bot.targets.current.pos if bot.targets.current else bot.team.destination(bot)
	var best := Vector3.INF
	var best_s := -INF
	for v in bot.director.vantage:
		var p := Vector3(v.x, v.y, v.z)
		if p.distance_to(spot) < 5.0:
			continue
		var d := p.distance_to(fight)
		if d > 80.0 or d < 14.0:
			continue
		var s := v.w - absf(d - 38.0) / 50.0 - p.distance_to(me) / 75.0 + bot.rng.randf() * 0.2
		for a: Node3D in bot.director.allies_of(bot.hero):
			if a.hero.id == "hawk" and a.global_position.distance_to(p) < 8.0:
				s -= 1.0
		for t in bot.memory.known(bot.now(), 6.0):
			if t.pos.distance_to(p) < 12.0:
				s -= 0.8
		if s > best_s:
			best_s = s
			best = p
	spot = best
	spot_time = bot.now()
	shots_here = 0
	return best


func options() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var me := bot.hero.global_position
	var eye := bot.hero.head_position()
	var close := nearest_visible()
	# Grappling Arrow: up to the sniping place, or away from a melee hero
	var wants_spot := bot.goal == "reposition" and spot != Vector3.INF and me.distance_to(spot) > 11.0
	if wants_spot or close < 9.0:
		var best := Vector3.INF
		var best_s := 0.0
		for v in bot.director.vantage:
			var p := Vector3(v.x, v.y, v.z)
			var d := p.distance_to(me)
			if d < 9.0 or d > 33.0:
				continue
			var s := 1.0 - p.distance_to(spot) / 30.0 if wants_spot else clampf(_gap(p) / 25.0, 0.0, 1.0)
			if s > best_s and bot.director.take_rays(1) and bot.director.clear_line(eye, p + Vector3.UP * 0.5):
				best = p
				best_s = s
		if best != Vector3.INF:
			out.append({"slot": 0, "score": 0.5 + best_s * 0.3 + (0.3 if close < 9.0 else 0.0), "mode": "point", "point": best + Vector3.UP * 0.1, "tolerance": 1.2, "time": 1.6, "why": "escape" if close < 9.0 else "high place"})
	# Scanner Arrow: somebody is there but out of sight
	if not bot.targets.visible():
		for t in bot.memory.known(bot.now(), 7.0):
			if t.source != "scan" and t.pos.distance_to(me) < 60.0 and t.age(bot.now()) > 0.8:
				out.append({"slot": 1, "score": 0.68, "mode": "point", "point": t.guess(bot.now()) + Vector3.UP * 0.8, "tolerance": 3.0, "time": 1.4, "why": "hidden enemy"})
				break
	# Perfect Aim
	var seen := bot.memory.visible_tracks().size()
	if seen > 0:
		var s := 0.28 + 0.25 * seen
		if bot.targets.current and bot.targets.current.health < 0.45:
			s += 0.12
		if bot.team.in_trouble(bot):
			s += 0.18
		if bot.director.clock < bot.team.push_until:
			s += 0.15
		if close < 8.0:
			s -= 0.3
		out.append({"slot": 2, "score": s, "mode": "self", "why": "%d in view" % seen})
	return out


func _gap(p: Vector3) -> float:
	var d := INF
	for t in bot.memory.known(bot.now(), 3.0):
		d = minf(d, t.pos.distance_to(p))
	return d
