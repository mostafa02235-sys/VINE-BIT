class_name NovaStrategy
extends AIHeroStrategy
## Defensive tank: between enemies and team, shields people who are being shot, recovers in cover.


func base_ranges() -> Vector3: return Vector3(3.5, 11, 28)


func weapon() -> Dictionary:
	return {"speed": bot.hero.abilities.primary.param("speed", 75.0), "gravity": 0.0}


func target_bonus(t: AIMemory.Track) -> float:
	# whoever threatens a team-mate comes first
	for a: Node3D in bot.director.allies_of(bot.hero):
		if t.pos.distance_to(a.global_position) < 8.0:
			return 0.22
	return 0.0


func goal_bonus(goal: String) -> float:
	match goal:
		"support": return 0.16
		"retreat": return 0.18 if health() < 0.45 else 0.0 # five quiet seconds start the healing
		"cover": return 0.10 if health() < 0.6 and not bot.targets.visible() else 0.0
	return 0.0


func options() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var me := bot.hero.global_position
	var near := 0
	for t in bot.memory.visible_tracks():
		if t.pos.distance_to(me) < 7.2:
			near += 1
	if near > 0:
		out.append({"slot": 0, "score": 0.52 + 0.2 * (near - 1) + bot.threat.pressure * 0.15, "mode": "self", "why": "%d too close" % near})
	var t := bot.targets.current
	if t and t.visible:
		var dist := t.pos.distance_to(me)
		# Pink Barrier: under fire, reloading, or a hurt team-mate right behind
		var need := bot.memory.recent_damage(bot.now(), 1.6) / bot.hero.health.max_health * 1.3
		var gun := bot.hero.abilities.primary as MagazineWeapon
		if gun.is_recharging():
			need += 0.22
		for a: Node3D in bot.director.allies_of(bot.hero):
			if a.global_position.distance_to(me) < 7.0 and a.health.ratio() < 0.6:
				need += 0.22
		if dist > 5.0 and t.who.hero.weapon != "blades" and not bot.team.shield_near(me):
			var wall := me + (t.pos - me).normalized() * 2.4
			if bot.director.walkable(me, wall) != Vector3.INF:
				out.append({"slot": 1, "score": 0.38 + need, "mode": "target", "tolerance": 12.0, "why": "under fire"})
	# Absolute Shield: for the group, in the open, not on top of another one
	var friends := 0
	var hurt := 0.0
	for a: Node3D in bot.director.allies_of(bot.hero):
		if a.global_position.distance_to(me) < 7.5:
			friends += 1
			hurt += 1.0 - a.health.ratio()
	var enemies := grouped(me, 34.0)
	if enemies > 0 and not bot.team.shield_near(me):
		var s := 0.08 + 0.17 * friends + 0.11 * enemies + hurt * 0.22 + bot.threat.pressure * 0.25
		if health() < 0.35:
			s += 0.28
		for k in bot.memory.visible_tracks():
			if AIThreatAssessment.ULTIMATES.any(func(u: String) -> bool: return k.who.effects.has(u)):
				s += 0.25
		if friends == 0 and health() > 0.5 and bot.director.allies_of(bot.hero).size() > 0:
			s -= 0.35 # alone: save it for the team
		out.append({"slot": 2, "score": s, "mode": "self", "why": "%d friends, %d enemies" % [friends, enemies]})
	return out
