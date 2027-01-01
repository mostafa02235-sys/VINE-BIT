class_name RavenStrategy
extends AIHeroStrategy
## Melee tank: covered approach, rush, combo; turns projectiles round; energy blades at range.


func phantom() -> bool:
	return bot.hero.effects.has("phantom_blades")


func base_ranges() -> Vector3:
	return Vector3(0.0, 12.0, 45.0) if phantom() else Vector3(0.0, 2.3, 26.0)


func weapon() -> Dictionary:
	return {"speed": 46.0 if phantom() else 0.0, "gravity": 0.0}


func target_bonus(t: AIMemory.Track) -> float:
	var s := 0.0
	if t.who.hero.weapon == "bow" and t.pos.distance_to(bot.hero.global_position) < 25.0:
		s += 0.25 # marksmen hate company
	if t.pos.y - bot.hero.global_position.y > 3.0 and not phantom():
		s -= 0.5 # out of reach
	return s


func goal_bonus(goal: String) -> float:
	return 0.08 if goal == "engage" else 0.0


func options() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var me := bot.hero.global_position
	var t := bot.targets.current
	# Deflect: shots from the front that hurt, and not busy cutting
	var fire := 0.0
	var front := 0
	for h in bot.memory.hits:
		if bot.now() - h.time < 1.2:
			fire += h.amount
			var d := h.from - me
			if d.length() > 6.0 and bot.hero.flat_aim().dot(Vector3(d.x, 0, d.z).normalized()) > 0.2:
				front += 1
	if front > 0 and nearest_visible() > 5.0:
		out.append({"slot": 1, "score": 0.42 + fire / bot.hero.health.max_health * 2.0 + 0.08 * front, "mode": "target", "tolerance": 25.0, "why": "under fire"})
	if t and t.visible:
		var dist := t.pos.distance_to(me)
		if dist > 4.5 and dist < 14.0 and absf(t.pos.y - me.y) < 4.0 and not phantom():
			var s := 0.45 + bot.personality.aggression * 0.25 + (0.25 if t.health < 0.3 else 0.0) - maxf(bot.threat.outnumbered, 0.0) * 0.12
			out.append({"slot": 0, "score": s, "mode": "target", "tolerance": 9.0, "why": "close the gap"})
		var crowd := visible_within(34.0)
		var ult := 0.24 + 0.22 * crowd + (0.14 if dist > 8.0 else 0.0) + (0.16 if t.health < 0.4 and dist > 6.0 else 0.0)
		if bot.director.clock < bot.team.push_until:
			ult += 0.15
		if dist > 42.0:
			ult -= 0.4
		out.append({"slot": 2, "score": ult, "mode": "self", "why": "%d enemies near" % crowd})
	return out
