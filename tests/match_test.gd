extends "res://tests/smoke_test.gd"
## PLAY VS BOTS from the lobby to a second match, by touch, plus the rules that keep bots honest.
## Run with --headless --fixed-fps 60.

var g: MatchGame
var hud: MatchHud


func _run() -> void:
	get_window().size = Vector2i(1560, 720)
	var kept := {"setup": GameState.match_setup, "hero": GameState.hero_id, "mode": GameState.mode_id, "form": GameState.form.duplicate(), "offset": GameState.adaptive_offset}
	Settings.set_language("en")
	GameState.match_setup = {}
	GameState.mode_id = "bots"
	await get_tree().process_frame
	_data()
	for s: Callable in [_menus, _match_flow, _senses, _rules, _commands, _routes, _ending, _again, _last_hit, _ffa, _spawns]:
		await s.call()
	GameState.match_setup = kept.setup
	GameState.hero_id = kept.hero
	GameState.mode_id = kept.mode
	GameState.form = kept.form
	GameState.adaptive_offset = kept.offset
	GameState.match_config = null
	GameState.save_profile()
	print("RESULT  %d passed, %d failed" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)


func press(n: String) -> void:
	var c := ui(n)
	check(c != null, "button %s is on screen" % n)
	if c:
		await tap(c.get_global_rect().get_center())
		await wait(0.15)


func until(f: Callable, limit := 60.0) -> bool:
	for i in int(limit * 60.0):
		if f.call():
			return true
		await get_tree().physics_frame
	return false


func _data() -> void:
	print("--- data")
	var t: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://maps/vine_arena/tactics.json"))
	check(t.layout_md5 == FileAccess.get_md5("res://maps/vine_arena/layout.json"), "navigation was baked from the current map")
	var names := {}
	for n: String in BotNames.POOL:
		names[n.to_lower()] = true
	check(names.size() >= 100 and names.size() == BotNames.POOL.size(), "%d different bot names" % names.size())
	var ok := true
	for i in 200:
		var c := MatchConfig.new()
		c.rng_seed = i + 1
		c.mode = "ffa" if i % 2 else "tdm"
		c.enemies = 15 if i % 2 else 8
		c.friends = 7
		var seen := {}
		for e: Dictionary in MatchRoster.build(c):
			ok = ok and not seen.has(e.name)
			seen[e.name] = true
	check(ok, "no name appears twice in a match (200 line-ups)")
	for k: String in ["reaction_min", "reaction_max"]:
		var d: Array = AIDifficulty.LEVELS[k]
		check(d[0] > d[1] and d[1] > d[2] and d[2] > d[3] and d[3] > d[4], "%s falls from Easy to Nightmare %s" % [k, d])
	var keys: Array = AIDifficulty.LEVELS.keys()
	check(not keys.any(func(k: String) -> bool: return k.contains("health") or k.contains("damage") or k.contains("cooldown")), "no level touches health, damage or cooldowns")


func _menus() -> void:
	print("--- menus")
	await _load_scene("res://scenes/lobby.tscn")
	await wait(0.8)
	await press("PlayBots")
	check(ui("Difficulty") != null, "Play VS Bots opens the match options")
	var s: MatchSetup = scene()._setup
	var pick := func(box: String, i: int) -> void:
		var list := ui(box).find_children("*", "Button", true, false)
		await tap((list[i] as Control).get_global_rect().get_center())
	await pick.call("Mode", 2)
	check(s.c.friends == 2 and s.c.enemies == 3, "3v3 sets 2 friends and 3 enemies")
	await pick.call("Mode", 5)
	check(s.c.mode == "ffa", "Free For All can be chosen")
	await pick.call("Mode", 4)
	check(s.c.mode == "tdm" and s.c.friends == 4 and s.c.enemies == 5, "5v5 sets 4 friends and 5 enemies")
	await pick.call("Enemies", 1)
	check(s.c.enemies == 6, "the number of enemy bots can be changed alone")
	await pick.call("Enemies", 0)
	await pick.call("Difficulty", 3)
	check(s.c.difficulty == 3, "Expert can be chosen")
	await pick.call("Limit", 0)
	await pick.call("Respawn", 0)
	check(s.c.limit == 10 and s.c.respawn_time == 3.0, "limit and respawn time follow the buttons")
	await pick.call("Limit", 2)
	await pick.call("Adaptive", 1)
	check(s.c.adaptive, "adaptive difficulty is optional and off by default")
	await press("SetupNext")
	await press("Pick_nova")
	check(GameState.hero_id == "nova", "the hero is chosen before the match")
	check(GameState.match_setup.get("difficulty") == 3, "options are remembered")
	await press("SetupNext")
	check(ui("StartNow") != null and GameState.roster.size() == 10, "the team introduction shows ten players")
	await press("StartNow")


func _load_scene(path: String) -> void:
	get_tree().change_scene_to_file(path)
	await get_tree().scene_changed
	while not scene().is_built():
		await get_tree().process_frame
	await get_tree().process_frame


func _match_flow() -> void:
	print("--- match")
	check(await wait_scene("VineArena"), "the match loads")
	g = scene().game
	hud = scene().hud.match_hud
	check(g.heroes.size() == 10 and g.director.bots.size() == 9 and g.player.hero.id == "nova", "one player and nine bots are on the map")
	check(scene().training == null, "no training tools in a match")
	check(await until(func() -> bool: return g.phase == MatchGame.Phase.COUNTDOWN), "the countdown starts")
	var at := {}
	for h in g.heroes:
		at[h] = h.global_position
	await physics(120)
	check(g.heroes.all(func(h: Player) -> bool: return at[h].distance_to(h.global_position) < 0.6), "nobody moves during the countdown")
	check(await until(func() -> bool: return g.phase == MatchGame.Phase.ACTIVE, 10.0), "the match starts")
	var fair := true
	for b in g.director.bots:
		var h := b.hero
		fair = fair and h.health.max_health == h.hero.max_health and not h.cheats.instant_ultimate and not h.health.infinite
	check(fair, "bots have the same health as the hero's data and no cheats")
	await physics(300)
	var moved := g.director.bots.filter(func(b: AIController) -> bool: return not at.has(b.hero) or at[b.hero].distance_to(b.hero.global_position) > 5.0)
	check(moved.size() >= 7, "bots leave the spawn (%d of 9)" % moved.size())


func _senses() -> void:
	print("--- senses")
	# freeze the game around one bot and one enemy and look at what it knows
	var b: AIController = g.director.bots.filter(func(x: AIController) -> bool: return x.hero.team == 1)[0]
	var others := g.heroes.filter(func(h: Player) -> bool: return h != b.hero and h != g.player)
	for h: Player in others:
		h.process_mode = Node.PROCESS_MODE_DISABLED
		h.global_position = Vector3(120, 60, 120)
	g.player.health.invulnerable = true
	b.hero.health.invulnerable = true
	var wall_side := Vector3(0, 0.3, -95)
	var hidden := Vector3(0, 0.3, -20)
	var space := g.get_world_3d().direct_space_state
	var ground := func(p: Vector3) -> Vector3:
		var r := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 30.0, p + Vector3.DOWN * 30.0, 1))
		return r.position + Vector3.UP * 0.1 if r else p
	b.hero.global_position = ground.call(wall_side)
	g.player.global_position = ground.call(hidden)
	scene().hud.controls.enabled = false
	g.player.input.clear()
	b.memory.tracks.clear()
	b.team._reports.clear()
	await physics(2)
	check(not g.director.clear_line(b.hero.head_position(), g.player.center()), "a building stands between the two")
	var leaked := false
	for i in 90:
		b.hero.global_position = ground.call(wall_side)
		b.hero.rig.yaw = PI
		await physics(1)
		leaked = leaked or not b.memory.visible_tracks().is_empty()
	check(not leaked and not b.memory.tracks.has(g.player), "a silent enemy behind a building stays unknown")
	# now in the open, in front of the bot
	var a: Vector3 = ground.call(Vector3(0, 0, 52))
	var c: Vector3 = ground.call(Vector3(0, 0, 30))
	b.memory.tracks.clear()
	var ticks := 0
	var face := atan2(-(c - a).x, -(c - a).z)
	while b.memory.visible_tracks().is_empty() and ticks < 240:
		b.hero.global_position = a
		b.hero.rig.yaw = face
		g.player.global_position = c
		ticks += 1
		await physics(1)
	check(ticks >= 8 and ticks < 90, "an enemy in plain sight is noticed after a human delay (%d ms on Expert)" % roundi(ticks * 1000.0 / 60.0))
	# behind its back
	b.memory.tracks.clear()
	var back := false
	for i in 40:
		b.hero.global_position = a
		b.hero.rig.yaw = face + PI
		g.player.global_position = c
		await physics(1)
		back = back or not b.memory.visible_tracks().is_empty()
	check(not back, "an enemy behind its back is not seen")
	# out of sight again: it remembers the last place, not the real one
	b.memory.tracks.clear()
	for i in 60:
		b.hero.global_position = a
		b.hero.rig.yaw = face
		g.player.global_position = c
		await physics(1)
	g.player.global_position = ground.call(hidden)
	for i in 60:
		b.hero.global_position = a
		await physics(1)
	var t: AIMemory.Track = b.memory.tracks.get(g.player)
	check(t != null and not t.visible and t.pos.distance_to(c) < 12.0 and t.pos.distance_to(g.player.global_position) > 20.0, "it keeps the last seen place and does not follow the enemy through walls")
	for i in 900:
		b.hero.global_position = a
		await physics(1)
	check(not b.memory.tracks.has(g.player) or not b.memory.known(g.director.clock, 8.0).has(t), "it forgets after a while")
	g.player.health.invulnerable = false
	b.hero.health.invulnerable = false
	var i := 0
	for h: Player in others:
		h.process_mode = Node.PROCESS_MODE_INHERIT
		h.global_position = g.spawner.respawn(h, false).origin
		h.velocity = Vector3.ZERO
		i += 1
	scene().hud.controls.enabled = true


func _rules() -> void:
	print("--- rules")
	var e: Player = g.heroes.filter(func(h: Player) -> bool: return h.team == 1 and h.health.is_alive())[0]
	var f: Player = g.heroes.filter(func(h: Player) -> bool: return h.team == 0 and h != g.player and h.health.is_alive())[0]
	f.health.invulnerable = false
	var hp := f.health.health
	Combat.hit(f, 50.0, g.player, f.center())
	check(f.health.health == hp, "team-mates take no damage while friendly fire is off")
	g._end_protection(e)
	e.health.invulnerable = false
	var before: int = g.scores[0]
	var mine := g.stats.of(g.player)
	var k := mine.eliminations
	Combat.hit(e, 99999.0, g.player, e.center())
	await physics(4)
	check(not e.health.is_alive() and g.scores[0] == before + 1 and mine.eliminations == k + 1, "an elimination counts for the player and the team")
	check(hud._feed.get_child_count() > 0 and hud._own.text == str(g.scores[0]), "feed and score follow")
	check(await until(func() -> bool: return e.health.is_alive(), 6.0), "the bot respawns")
	check(g.is_protected(e) and e.health.invulnerable, "a fresh spawn is protected")
	var foe := INF
	for h in g.heroes:
		if h.team == 0 and h.health.is_alive():
			foe = minf(foe, h.global_position.distance_to(e.global_position))
	check(foe > 12.0, "it appears away from its enemies (%.0f m)" % foe)
	g._end_protection(g.player)
	g.player.health.invulnerable = false
	g.player.health.take_damage(99999.0)
	await physics(5)
	check(scene().hud._dead.visible and not g.player.health.is_alive(), "the player can be eliminated")
	check(await until(func() -> bool: return g.player.health.is_alive(), 6.0), "and respawns")
	check(not scene().hud._dead.visible and g.is_protected(g.player), "with protection")
	g.player.input.press_ability(0)
	g.player.input.fire = true
	await physics(20)
	check(not g.is_protected(g.player), "attacking ends the protection")


func _commands() -> void:
	print("--- commands")
	var ct: TouchControls = scene().hud.controls
	g.player.health.invulnerable = true
	await tap(ct.button_position("command"))
	check(hud.wheel.visible, "the speech button opens the wheel")
	await physics(5)
	await tap(hud.wheel.slice_position(2))
	check(not hud.wheel.visible and g.director.team(0).order == "follow", "Follow Me! reaches the team")
	var friends := g.director.bots.filter(func(b: AIController) -> bool: return b.hero.team == 0)
	for b: AIController in friends:
		b.obeys = true
	check(hud.command("attack") == 0, "commands have a cooldown")
	await physics(100)
	check(friends.any(func(b: AIController) -> bool: return b.goal == "order"), "bots act on it")
	for kind: String in ["attack", "defend", "group", "help", "enemy", "retreat", "thanks", "ping"]:
		hud._ready_in = 0.0
		hud.command(kind)
		await physics(20)
	check(hud._marks.list.size() > 0, "places are marked on the map")
	hud._ready_in = 0.0
	g.player.ultimate.add(-100.0)
	check(hud.command("ultimate") == 0 or g.player.ultimate.is_ready(), "Ultimate Ready! needs a ready ultimate")
	await tap(ct.button_position("training"))
	check(hud.board != null, "the scoreboard opens")
	await tap(ct.button_position("pause"))
	check(get_tree().paused, "pause stops the match")
	var left := g.time_left
	await wait(0.4)
	check(g.time_left == left and ui("Respawn") == null, "the clock waits, and there is no free respawn")
	await press("Resume")
	g.player.health.invulnerable = false


## Upstairs, onto the deck, and round a wall that was not there when the navigation was baked.
func _routes() -> void:
	print("--- routes")
	var b: AIController = g.director.bots.filter(func(x: AIController) -> bool: return x.hero.team == 0)[0]
	for h in g.heroes:
		if h != b.hero:
			h.health.invulnerable = true
			h.process_mode = Node.PROCESS_MODE_DISABLED
			if h != g.player:
				h.global_position = Vector3(125, 60, 125)
	var left := g.time_left
	for r: Array in [["the upper floor of the training centre", Vector3(-4, 0.3, -36), Vector3(-7, 5.0, -58)], ["the sky deck", Vector3(30, 0.3, -18), Vector3(52, 6.1, -20)], ["the far side of a new wall", Vector3(0, 0.3, 62), Vector3(0, 0.3, 24)]]:
		if not b.hero.health.is_alive():
			b.hero.respawn()
		b.hero.health.invulnerable = true
		b.hero.global_position = g.director.snap(r[1]) + Vector3.UP * 0.1
		b.hero.velocity = Vector3.ZERO
		b.nav.stop()
		var wall: StaticBody3D
		if String(r[0]).contains("wall"):
			wall = StaticBody3D.new()
			var s := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(14, 8, 0.6)
			s.shape = box
			wall.add_child(s)
			g.add_child(wall)
			wall.global_position = Vector3(0, 3, 43)
		var t := 0
		var goal: Vector3 = g.director.snap(r[2])
		while t < 2400 and b.hero.global_position.distance_to(goal) > 3.0:
			t += 1
			b.memory.tracks.clear()
			b.team.order = "defend"
			b.team.order_point = goal
			b.team.order_until = g.director.clock + 10.0
			b._offset = Vector3.ZERO
			b.obeys = true
			await physics(1)
		check(b.hero.global_position.distance_to(goal) <= 3.0, "a bot finds its way to %s (%.0f s)" % [r[0], t / 60.0])
		if wall:
			wall.queue_free()
	b.hero.health.invulnerable = false
	g.time_left = left
	for h: Player in g.heroes:
		h.health.invulnerable = false
		h.process_mode = Node.PROCESS_MODE_INHERIT
		if h != b.hero and h != g.player:
			h.global_position = g.spawner.respawn(h, false).origin


func _ending() -> void:
	print("--- ending")
	var matches: int = GameState.stats.get("matches", 0)
	var old := MatchHistory.load_all().size()
	check(await until(func() -> bool: return g.phase == MatchGame.Phase.OVER, 420.0), "the match ends by itself (%d : %d after %s)" % [g.scores[0], g.scores[1], MatchUi.clock(g.played)])
	check(await until(func() -> bool: return hud.results != null, 5.0), "results appear")
	await wait(0.5)
	var kills := 0
	var deaths := 0
	for e in g.stats.entries:
		kills += e.eliminations
		deaths += e.deaths
	check(kills <= deaths and kills == g.scores[0] + g.scores[1], "scores add up (%d eliminations, %d deaths)" % [kills, deaths])
	check(g.result.outcome == ("draw" if g.scores[0] == g.scores[1] else ("victory" if g.scores[0] > g.scores[1] else "defeat")), "the outcome matches the score (%s)" % g.result.outcome)
	check((ui("Outcome") as Label).text == String(g.result.outcome).to_upper(), "and is shown")
	check(GameState.stats.get("matches", 0) == matches + 1 and MatchHistory.load_all().size() == mini(old + 1, 30), "the match is in the local history")
	check(absf(GameState.adaptive_offset) <= 1.0 and GameState.form.size() > 0, "the adaptive level moved within its limit (%.2f)" % GameState.adaptive_offset)


func _again() -> void:
	print("--- play again")
	var first := g.get_instance_id()
	await press("PlayAgain")
	await press("StartNow")
	await wait(0.5)
	check(await wait_scene("VineArena") and await until(func() -> bool: return scene() != null and scene().get("game") != null and scene().game.get_instance_id() != first and not Router.busy, 60.0), "Play Again loads a new match")
	g = scene().game
	hud = scene().hud.match_hud
	check(g.scores.values().all(func(v: int) -> bool: return v == 0) and g.stats.entries.all(func(e: MatchStats.Entry) -> bool: return e.dealt == 0.0), "everything starts from zero")
	scene().hud.set_paused(true)
	await wait(0.2)
	await press("ReturnToLobby")
	check(await wait_scene("Lobby"), "back to the lobby")
	check(GameState.match_config == null, "and out of the match")
	await wait(0.5)
	await press("Training")
	check(await wait_scene("VineArena") and scene().training != null and scene().game == null, "the Training Ground still works")
	check(not Combat.mixed and not Combat.friendly_fire, "with its own rules")


## The winning elimination comes from an ability that is still running.
func _last_hit() -> void:
	print("--- last hit")
	var c := MatchConfig.new()
	c.friends = 0
	c.enemies = 1
	c.limit = 1
	GameState.hero_id = "raven"
	GameState.match_config = c
	GameState.roster = MatchRoster.build(c)
	await _load_scene(Router.ARENA)
	g = scene().game
	await until(func() -> bool: return g.phase == MatchGame.Phase.ACTIVE, 15.0)
	var e: Player = g.director.bots[0].hero
	e.process_mode = Node.PROCESS_MODE_DISABLED
	g.player.global_position = g.director.snap(Vector3(0, 0, 50)) + Vector3.UP * 0.1
	e.global_position = g.director.snap(Vector3(0, 0, 42)) + Vector3.UP * 0.1
	g.player.rig.yaw = 0.0
	g.player.rig.pitch = 0.0
	await physics(20)
	e.health.invulnerable = false
	e.health.health = 40.0
	check(g.player.abilities.slots[0].try_activate(), "RAVEN rushes at the last enemy")
	check(await until(func() -> bool: return g.phase == MatchGame.Phase.OVER, 3.0), "and the match ends with that hit")
	check(g.scores[0] == 1 and g.player.abilities.slots.all(func(a: Ability) -> bool: return not a.active), "every ability stops cleanly")


func _ffa() -> void:
	print("--- free for all")
	var c := MatchConfig.new()
	c.mode = "ffa"
	c.enemies = 7
	c.difficulty = 2
	c.minutes = 1.0
	c.rng_seed = 3
	GameState.match_config = c
	GameState.roster = MatchRoster.build(c)
	await _load_scene(Router.ARENA)
	g = scene().game
	hud = scene().hud.match_hud
	check(g.scores.size() == 8, "eight sides")
	check(await until(func() -> bool: return g.phase == MatchGame.Phase.ACTIVE, 15.0), "starts")
	var d := INF
	for a in g.heroes:
		for b in g.heroes:
			if a != b:
				d = minf(d, a.global_position.distance_to(b.global_position))
	check(d > 12.0, "nobody starts next to anybody (%.0f m)" % d)
	check(await until(func() -> bool: return hud.results != null, 90.0), "ends and shows results")


func _spawns() -> void:
	print("--- spawns")
	var s := g.spawner
	var space := g.get_world_3d().direct_space_state
	var bad := 0
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 1.8
	for p in s.points:
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = cap
		q.transform = Transform3D(Basis(), p + Vector3.UP * 1.05)
		q.collision_mask = 1
		var floor_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP, p + Vector3.DOWN * 1.5, 1))
		if not space.intersect_shape(q, 1).is_empty() or floor_hit.is_empty():
			bad += 1
	check(bad == 0, "%d spawn places are free and on the ground (%d bad)" % [s.points.size(), bad])
