class_name AdaptiveDifficulty
## Optional: after each match the bots' level moves a little towards the player's form. Only the level
## (reactions, aim, decisions) moves, never health or damage, and at most one level from the chosen one.

const LIMIT := 1.0
const STEP := 0.3


static func level_for(c: MatchConfig) -> float:
	return clampf(c.difficulty + (GameState.adaptive_offset if c.adaptive else 0.0), 0.0, 4.0)


## 0 = struggling, 0.5 = even, 1 = dominating.
static func performance(e: MatchStats.Entry, minutes: float) -> float:
	var m := maxf(minutes, 0.5)
	var parts := [
		[clampf(e.accuracy() / 0.50, 0, 1), 0.15],
		[clampf(e.average_life() / 70.0, 0, 1), 0.20],
		[clampf((e.eliminations + 0.5) / (e.deaths + 0.5) / 2.0, 0, 1), 0.35],
		[clampf(e.dealt / m / 900.0, 0, 1), 0.15],
		[clampf(e.moved / m / 300.0, 0, 1), 0.05],
		[clampf((e.abilities + e.ultimates * 2) / m / 8.0, 0, 1), 0.10],
	]
	var sum := 0.0
	for p: Array in parts:
		sum += p[0] * p[1]
	return sum


static func learn(e: MatchStats.Entry, minutes: float) -> float:
	var p := performance(e, minutes)
	GameState.form.append(snappedf(p, 0.001))
	while GameState.form.size() > 10:
		GameState.form.pop_front()
	# the last three matches count, the newest most
	var recent: Array = GameState.form.slice(-3)
	var avg := 0.0
	var w := 0.0
	for i in recent.size():
		avg += float(recent[i]) * (i + 1)
		w += i + 1
	avg /= w
	GameState.adaptive_offset = clampf(GameState.adaptive_offset + clampf((avg - 0.5) * 1.6, -STEP, STEP), -LIMIT, LIMIT)
	return p
