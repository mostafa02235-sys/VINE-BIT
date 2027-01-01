class_name StrikerStrategy
extends AIHeroStrategy
## Aggressive damage dealer: medium range, steady pressure, dashes in to finish and out to survive.


func base_ranges() -> Vector3: return Vector3(5.5, 14, 30)


func weapon() -> Dictionary:
	return {"speed": bot.hero.abilities.primary.param("speed", 58.0), "gravity": 0.0}


func target_bonus(t: AIMemory.Track) -> float:
	return 0.25 if t.health < 0.35 else 0.0


func goal_bonus(goal: String) -> float:
	# keep the Overheat stacks alive
	if goal == "engage" and bot.hero.abilities.passive is Overheat:
		return (bot.hero.abilities.passive as Overheat).stacks * 0.012
	return 0.0


func options() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var me := bot.hero.global_position
	var t := bot.targets.current
	# Fire Dash: out of trouble
	if bot.threat.pressure > 0.85 and health() < 0.5:
		var d := escape(12.0)
		if d != Vector3.ZERO:
			out.append({"slot": 0, "score": 0.55 + bot.threat.pressure * 0.3, "mode": "dir", "dir": d, "why": "escape"})
	if t and t.visible:
		var to := t.pos - me
		var dist := to.length()
		to.y = 0
		var through := grouped(me + to.normalized() * 7.0, 6.0)
		if absf(t.pos.y - me.y) < 1.5 and dist > 4.0 and dist < 12.5 and health() > 0.35:
			var s := 0.38 + bot.personality.aggression * 0.3 + (0.3 if t.health < 0.25 else 0.0) + 0.14 * (through - 1)
			out.append({"slot": 0, "score": s, "mode": "dir", "dir": to.normalized(), "why": "close in"})
		elif dist > 18.0 and dist < 26.0 and t.health < 0.35:
			out.append({"slot": 0, "score": 0.62, "mode": "dir", "dir": to.normalized(), "why": "chase"})
		# Ricochet: worth it when the orb can jump on
		if dist < 32.0:
			var near := grouped(t.pos, 13.0)
			out.append({"slot": 1, "score": 0.42 + 0.24 * (near - 1) + (0.15 if t.health < 0.2 else 0.0), "mode": "target", "speed": 34.0, "why": "%d close together" % near})
		# Shadow Ghost
		var crowd := visible_within(28.0)
		var ult := 0.25 + 0.24 * crowd
		if dist < 22.0 and t.health < 0.4:
			ult += 0.2
		if bot.threat.pressure > 0.9 and health() < 0.45:
			ult += 0.35
		if bot.director.clock < bot.team.push_until:
			ult += 0.15
		if dist > 34.0:
			ult -= 0.5
		out.append({"slot": 2, "score": ult, "mode": "self", "why": "%d enemies near" % crowd})
	return out
