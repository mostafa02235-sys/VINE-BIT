extends Node
## Shooting range for bots: one bot fires for 20 s at a dummy hero that stands, strafes evenly or
## dodges at random. Prints the share of hits per level, used to tune ai_difficulty.gd.

func _ready() -> void:
	get_tree().current_scene = null
	_run.call_deferred()


func _run() -> void:
	for weapon in ["striker", "nova", "hawk"]:
		for dist: float in ([14.0, 26.0] if weapon != "hawk" else [24.0, 45.0]):
			var line := "%-8s %2.0f m " % [weapon, dist]
			for level in 5:
				var cell := ""
				for mode in 3:
					cell += "%3d" % roundi(await _shoot(weapon, dist, level, mode))
				line += " | " + cell
			print(line)
	get_tree().quit()


func _shoot(hero: String, dist: float, level: int, mode: int) -> float:
	var c := MatchConfig.new()
	c.spectate = true
	c.friends = 0
	c.enemies = 1
	c.difficulty = level
	c.minutes = 9
	c.rng_seed = 5
	GameState.match_config = c
	GameState.roster = MatchRoster.build(c)
	GameState.roster[0].hero = hero
	GameState.roster[1].hero = "striker"
	GameState.roster[0].level = level
	get_tree().change_scene_to_file(Router.ARENA)
	await get_tree().scene_changed
	var arena := get_tree().current_scene
	while not arena.is_built():
		await get_tree().process_frame
	var g: MatchGame = arena.game
	while g.phase != MatchGame.Phase.ACTIVE:
		await get_tree().physics_frame
	var a := g.heroes[0]
	var b := g.heroes[1]
	var bot := g.director.bots[0]
	bot.personality = AIPersonality.make("balanced", bot.rng)
	bot.personality.accuracy = 1.0
	g.director.bots.remove_at(1)
	var base := Vector3(0, 0.3, 60)
	b.health.infinite = true
	var phase := 1.0
	var t := 0.0
	var turn := 0.0
	for i in 1200:
		a.global_position = Vector3(base.x, arena.height_at(base.x, base.z) + 0.05, base.z)
		b.ultimate.percent = 0
		a.ultimate.percent = 0
		turn -= 1.0 / 60
		if mode == 1 and absf(b.global_position.x) > 5.0:
			phase = -signf(b.global_position.x)
		if mode == 2 and turn < 0:
			turn = randf_range(0.4, 1.2)
			phase = [-1.0, 1.0, 0.0][randi() % 3]
		if absf(b.global_position.x) > 9:
			phase = -signf(b.global_position.x)
		var z := base.z - dist
		if i == 0:
			b.global_position = Vector3(0, arena.height_at(0, z) + 0.1, z)
			a.rig.yaw = 0.0
		b.input.move = Vector2(phase, 0) if mode > 0 else Vector2.ZERO
		b.rig.yaw = 0.0
		b.global_position.z = z
		if not bot.targets.visible():
			a.rig.yaw = 0.0 # keeps looking until the dummy is noticed
		t += 1
		await get_tree().physics_frame
	var e := g.stats.of(a)
	if OS.has_environment("DBG"):
		print("    lv %d mode %d shots %d hits %d goal %s target %s vis %s off %.1f err %s aware %s" % [level, mode, e.shots, e.hits, bot.goal, bot.targets.current != null, bot.targets.visible(), bot.aim.off, bot.aim.error, bot.memory.track(b).awareness])
	return e.accuracy() * 100.0
