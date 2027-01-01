extends "res://tests/capture.gd"
## Screenshots of PLAY VS BOTS from the running game. STAGE=menus | match. The fighting is done by the
## bots themselves; the local hero is moved by the same AI so that real situations appear on screen.

func _run() -> void:
	Settings.use_preset(int(OS.get_environment("QUALITY")) if OS.has_environment("QUALITY") else 2)
	Settings.set_language(OS.get_environment("GAMELANG") if OS.has_environment("GAMELANG") else "en")
	RenderingServer.render_loop_enabled = false
	if OS.get_environment("STAGE") == "menus":
		await _menus()
	else:
		await _match()
	print("CAPTURE DONE")
	get_tree().quit()


## Long waits run with the HUD hidden: every redraw of it costs the software renderer about 9 MB until
## its pool is full, which is more memory than the test machine has.
func quiet(on: bool) -> void:
	RenderingServer.render_loop_enabled = false
	var h: CanvasLayer = scene().hud
	h.visible = not on


func _menus() -> void:
	get_tree().change_scene_to_file("res://scenes/lobby.tscn")
	await get_tree().scene_changed
	await frames(70)
	await snap("m_lobby", 4)
	scene()._open_bots()
	await frames(20)
	await snap("m_setup")
	scene()._setup._show_heroes()
	await frames(20)
	await snap("m_heroes")
	GameState.hero_id = "nova"
	var c := MatchConfig.new()
	c.rng_seed = 5
	c.difficulty = 3
	var t := TeamIntro.open(scene()._root, c)
	t._gone = true
	await frames(90)
	await snap("m_intro")
	t.queue_free()
	c.mode = "ffa"
	c.enemies = 9
	t = TeamIntro.open(scene()._root, c)
	t._gone = true
	await frames(110)
	await snap("m_intro_ffa")
	t.queue_free()
	scene()._setup.queue_free()
	scene()._setup = null
	await frames(5)
	scene()._open_profile()
	await frames(20)
	await snap("m_profile")
	scene()._open_missions()
	await frames(20)
	await snap("m_missions")


func _match() -> void:
	var c := MatchConfig.new()
	c.rng_seed = int(OS.get_environment("SEED")) if OS.has_environment("SEED") else 11
	c.difficulty = 3
	c.mode = OS.get_environment("MODE") if OS.has_environment("MODE") else "tdm"
	if c.mode == "ffa":
		c.enemies = 9
	c.time_of_day = int(OS.get_environment("HOUR")) if OS.has_environment("HOUR") else 1
	c.minutes = float(OS.get_environment("MINUTES")) if OS.has_environment("MINUTES") else 3.0
	if OS.has_environment("HERO"):
		GameState.hero_id = OS.get_environment("HERO")
	GameState.match_config = c
	GameState.roster = MatchRoster.build(c)
	get_tree().change_scene_to_file("res://scenes/vine_arena.tscn")
	await get_tree().scene_changed
	while not scene().is_built():
		await get_tree().process_frame
	var g: MatchGame = scene().game
	var n := int(OS.get_environment("COUNT")) if OS.has_environment("COUNT") else 6
	quiet(true)
	while g.phase != MatchGame.Phase.COUNTDOWN:
		await physics(1)
	await physics(150)
	quiet(false)
	if n > 0:
		await snap("g_countdown", 1)
	quiet(true)
	while g.phase != MatchGame.Phase.ACTIVE:
		await physics(1)
	var pilot := g.director.add_bot(g.player, 3.0, AIPersonality.make("aggressive", RandomNumberGenerator.new()), 5)
	g.director.team(g.player.team).human = null
	scene().hud.controls.set_process(false)
	var i := 0
	var guard := 0
	while i < n and guard < 9000 and g.phase == MatchGame.Phase.ACTIVE:
		guard += 1
		quiet(true)
		await physics(1)
		# a picture when something is going on in view
		if pilot.targets.visible() and g.player.health.is_alive() and guard > 200 and pilot.threat.pressure > 0.2:
			quiet(false)
			RenderingServer.render_loop_enabled = true
			await physics(6)
			await snap("g_fight_%d" % i, 1)
			i += 1
			guard += 200
			quiet(true)
			await physics(200)
	quiet(false)
	if OS.get_environment("PART") == "fight":
		return
	if OS.get_environment("PART") == "end":
		quiet(true)
		while g.phase == MatchGame.Phase.ACTIVE:
			await physics(10)
		quiet(false)
		await _end()
		return
	scene().hud.match_hud.toggle_board()
	await frames(5)
	await snap("g_board", 1)
	scene().hud.match_hud.toggle_board()
	scene().hud.match_hud.wheel.open()
	await frames(20)
	await snap("g_wheel", 1)
	scene().hud.match_hud.wheel.close()
	quiet(true)
	while not g.player.health.is_alive():
		await physics(1)
	quiet(false)
	scene().hud.match_hud.command("attack")
	Settings.values.ai_debug = true
	Settings.changed.emit("ai_debug")
	await physics(30)
	await snap("g_debug", 1)
	Settings.values.ai_debug = false
	Settings.changed.emit("ai_debug")
	g.player.health.take_damage(99999.0)
	await physics(40)
	await snap("g_dead", 1)
	quiet(true)
	while g.phase == MatchGame.Phase.ACTIVE:
		await physics(10)
	quiet(false)
	await _end()


func _end() -> void:
	while scene().hud.match_hud.results == null:
		await physics(5)
	await frames(130)
	await snap("g_results", 2)
	scene().hud.match_hud.results._show(1)
	await frames(5)
	await snap("g_table", 2)
