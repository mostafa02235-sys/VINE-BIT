class_name MatchRoster
## Decides who plays: names, heroes, temperaments, colours. Made before the loading screen so the team
## introduction shows exactly the line-up that will spawn.

const FFA_COLORS := ["#38ff6e", "#ff5a4a", "#4fb4ff", "#ffd257", "#b46bff", "#ff7fb8", "#5cf0e0", "#ff9a3c", "#a8ff4a", "#7c8cff", "#ff4fd0", "#d8d8e8", "#c98f5a", "#6fd18a", "#ffef8a", "#9fb7c9"]
const ALLY := Color("#4fb4ff")
const ENEMY := Color("#ff5a4a")


static func build(c: MatchConfig) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = c.rng_seed if c.rng_seed != 0 else randi()
	var pool: Array = c.heroes if not c.heroes.is_empty() else HeroRegistry.HEROES.keys()
	var out := []
	var level := AdaptiveDifficulty.level_for(c)
	var names := BotNames.pick(c.bot_count() + (1 if c.spectate else 0), rng, [GameState.username])
	if not c.spectate:
		var id: String = HeroRegistry.HEROES.keys()[rng.randi() % 4] if c.random_hero else GameState.hero_id
		out.append({"name": GameState.username, "hero": id, "team": 0, "bot": false, "personality": "", "level": level, "seed": 0})
	var bags := {}
	var add := func(team: int) -> void:
		# a shuffled bag per team keeps line-ups varied: no second copy before every hero was picked
		if not bags.has(team) or (bags[team] as Array).is_empty():
			bags[team] = pool.duplicate()
			if not c.spectate and team == 0 and c.mode != "ffa" and pool.size() > 1 and out.size() == 1:
				bags[team].erase(out[0].hero)
		var bag: Array = bags[team]
		var hero: String = bag.pop_at(rng.randi() % bag.size())
		var kind := c.personality if c.personality != "" else String(AIPersonality.TYPES.keys()[rng.randi() % AIPersonality.TYPES.size()])
		out.append({"name": names.pop_back(), "hero": hero, "team": team, "bot": true, "personality": kind, "level": clampf(level + rng.randf_range(-0.12, 0.12), 0.0, 4.0), "seed": rng.randi() % 100000 + 1})
	if c.mode == "ffa":
		for i in c.enemies + (1 if c.spectate else 0):
			add.call(i if c.spectate else i + 1)
	else:
		for i in c.friends + (1 if c.spectate else 0):
			add.call(0)
		for i in c.enemies:
			add.call(1)
	return out


static func color(team: int, ffa: bool) -> Color:
	if ffa:
		return Color(FFA_COLORS[team % FFA_COLORS.size()])
	return ALLY if team == 0 else ENEMY
