extends Node
## Plays complete matches between bots without a screen and reports what really happened.
## SIM="name:mode:teamA:teamB:level:minutes:seeds" entries separated by spaces, for example
##   SIM="5v5:tdm:*****:*****:3:4:3 duel:tdm:striker:hawk:3:3:4" godot --headless --fixed-fps 60 --path . res://tests/bot_sim.tscn
## The mode is tdm or ffa; "tdm+ult" gives everybody a full ultimate all the time. The level can differ
## per team: 3/1. Teams are hero names joined by commas, or * for a mixed team member.

var failures := 0


func _ready() -> void:
	get_tree().current_scene = null # survives the scene changes
	_run.call_deferred()


func _run() -> void:
	await get_tree().process_frame
	var spec := OS.get_environment("SIM") if OS.has_environment("SIM") else "5v5:tdm:*****:*****:2:3:1"
	for s in spec.split(" ", false):
		var p := s.split(":")
		var sum := {}
		for i in int(p[6]):
			await _match(p, 1000 + i * 37, sum)
		_report(p[0], sum, int(p[6]))
	print("SIM DONE failures ", failures)
	GameState.match_config = null
	get_tree().quit(0 if failures == 0 else 1)


func _team(text: String) -> Array:
	return Array(text.split("", false)) if text.begins_with("*") else Array(text.split(",", false))


func _match(p: PackedStringArray, rng_seed: int, sum: Dictionary) -> void:
	var c := MatchConfig.new()
	c.mode = p[1].trim_suffix("+ult")
	c.unlimited_ultimate = p[1].ends_with("+ult")
	var a := _team(p[2])
	var b := _team(p[3])
	c.spectate = true
	c.friends = a.size() - 1
	c.enemies = b.size() if c.mode == "tdm" else a.size() + b.size() - 1
	c.difficulty = int(p[4])
	c.minutes = float(p[5])
	c.limit = 999
	c.respawn_time = 4.0
	c.rng_seed = rng_seed
	seed(rng_seed)
	var roster := MatchRoster.build(c)
	var all := a + b
	for i in roster.size():
		if all[i] != "*":
			roster[i].hero = all[i]
	if p[4].contains("/"): # different level per team
		for r: Dictionary in roster:
			r.level = float(p[4].get_slice("/", r.team))
	GameState.match_config = c
	GameState.roster = roster
	get_tree().change_scene_to_file(Router.ARENA)
	await get_tree().scene_changed
	var arena := get_tree().current_scene
	while not arena.is_built():
		await get_tree().process_frame
	var g: MatchGame = arena.game
	var track := {}
	var goals := {}
	var t0 := Time.get_ticks_msec()
	var mem0 := Performance.get_monitor(Performance.MEMORY_STATIC)
	while g.phase != MatchGame.Phase.OVER:
		await get_tree().physics_frame
		for bot in g.director.bots:
			var what: String = bot.goal if bot.goal != "engage" else "engage/" + bot.combat.tree.trace
			if bot.hero.health.is_alive():
				goals[what] = int(goals.get(what, 0)) + 1
			if bot.hero.global_position.y < -12.0:
				failures += 1
				print("FAIL fell out of the map")
			# wants to move for 6 s but stays within a metre: that is a stuck bot a player would notice
			var k := [bot.hero.global_position, g.played]
			if not track.has(bot) or bot.nav.direction == Vector3.ZERO or not bot.hero.health.is_alive() or (track[bot][0] as Vector3).distance_to(k[0]) > 1.0:
				track[bot] = k
			elif g.played - float(track[bot][1]) > 6.0:
				track[bot] = k
				sum.frozen = int(sum.get("frozen", 0)) + 1
				print("      stuck: %s %s goal %s at %s -> %s path %d failed %s" % [bot.hero.display_name, bot.hero.hero.id, bot.goal, k[0], bot.nav.goal, bot.nav.path.size(), bot.nav.failed])
	for bot in g.director.bots:
		for i in 3:
			sum["slot%d_%s" % [i, bot.hero.hero.id]] = int(sum.get("slot%d_%s" % [i, bot.hero.hero.id], 0)) + bot.abilities.uses[i]
	for k: String in g.director.stats:
		sum[k] = (maxi(int(sum.get(k, 0)), g.director.stats[k]) if k == "worst" else int(sum.get(k, 0)) + g.director.stats[k])
	sum.minutes = float(sum.get("minutes", 0.0)) + g.played / 60.0
	sum.real = float(sum.get("real", 0.0)) + (Time.get_ticks_msec() - t0) / 1000.0
	sum.memory = maxf(sum.get("memory", 0.0), (Performance.get_monitor(Performance.MEMORY_STATIC) - mem0) / 1048576.0)
	sum.wins = (sum.get("wins", {}) as Dictionary)
	sum.wins[g.leader()] = int(sum.wins.get(g.leader(), 0)) + 1
	sum.scores = (sum.get("scores", []) as Array) + [g.scores.values()]
	var hs: Dictionary = sum.get("heroes", {})
	for e in g.stats.entries:
		var h: Dictionary = hs.get(e.hero_id, {"n": 0, "elims": 0, "deaths": 0, "assists": 0, "dealt": 0.0, "taken": 0.0, "blocked": 0.0, "shots": 0, "hits": 0, "ults": 0, "abil": 0, "life": 0.0, "won": 0})
		h.n += 1; h.elims += e.eliminations; h.deaths += e.deaths; h.assists += e.assists; h.dealt += e.dealt; h.taken += e.taken
		h.blocked += e.blocked; h.shots += e.shots; h.hits += e.hits; h.ults += e.ultimates; h.abil += e.abilities; h.life += e.average_life()
		h.won += 1 if g.leader() == e.team else 0
		hs[e.hero_id] = h
	sum.heroes = hs
	var gs: Dictionary = sum.get("goals", {})
	for k: String in goals:
		gs[k] = int(gs.get(k, 0)) + goals[k]
	sum.goals = gs


func _report(title: String, s: Dictionary, n: int) -> void:
	var m: float = s.minutes
	print("=== %s  %d match(es), %.1f min of play in %.0f s" % [title, n, m, s.real])
	print("  scores %s  wins %s" % [s.scores, s.wins])
	for id: String in s.heroes:
		var h: Dictionary = s.heroes[id]
		var per: float = m / n * h.n
		print("  %-8s K/D/A %d/%d/%d  dmg/min %.0f  taken/min %.0f  blocked/min %.0f  accuracy %d%%  life %.0f s  abilities/min %.1f  ults/min %.2f  win %d%%  slots %s" % [id, h.elims, h.deaths, h.assists, h.dealt / per, h.taken / per, h.blocked / per, 100.0 * h.hits / maxf(h.shots, 1), h.life / h.n, h.abil / per, h.ults / per, 100.0 * h.won / h.n, [s.get("slot0_" + id, 0), s.get("slot1_" + id, 0), s.get("slot2_" + id, 0)]])
	var total := 0
	for k: String in s.goals:
		total += s.goals[k]
	var parts := []
	for k: String in s.goals:
		parts.append("%s %d%%" % [k, 100.0 * s.goals[k] / total])
	print("  goals ", ", ".join(parts))
	print("  navigation: paths %d, caught %d, rerouted %d, gave up %d, unreachable %d, stuck over 6 s: %d" % [s.paths, s.stuck, s.rerouted, s.gave_up, s.unreachable, s.get("frozen", 0)])
	print("  AI cost: %.2f ms per tick average, %.1f ms worst; %.2f ms per decision; rays per tick %.1f; memory +%.1f MB" % [s.usec / 1000.0 / s.ticks, s.worst / 1000.0, s.think_usec / 1000.0 / s.thinks, float(s.rays) / s.ticks, s.memory])
