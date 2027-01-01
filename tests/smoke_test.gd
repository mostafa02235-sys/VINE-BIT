extends Node
## End-to-end playthrough driven by simulated touches. Run with:
##   godot --path . res://tests/smoke_test.tscn            (add --headless for logic only)
## Exit code 0 = every check passed. With SHOTS=<dir> it also saves screenshots.

var fails := 0
var passes := 0
var shots := OS.get_environment("SHOTS")


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# detach from the scene slot so scene changes do not free the test
	get_tree().set_deferred("current_scene", null)
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	if ok:
		passes += 1
	else:
		fails += 1
	print(("PASS  " if ok else "FAIL  ") + what)


func wait(t: float) -> void:
	await get_tree().create_timer(t, true, false, true).timeout


func physics(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func shot(n: String) -> void:
	if shots == "" or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [shots, n])


func touch(i: int, p: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = get_viewport().get_final_transform() * p
	e.pressed = down
	Input.parse_input_event(e)


func drag(i: int, p: Vector2, rel: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = i
	e.position = get_viewport().get_final_transform() * p
	e.relative = rel * get_viewport().get_final_transform().get_scale()
	Input.parse_input_event(e)


func tap(p: Vector2, i := 5) -> void:
	touch(i, p, true)
	await wait(0.08)
	touch(i, p, false)
	await wait(0.08)


func scene() -> Node:
	return get_tree().current_scene


func ui(n: String) -> Control:
	var l := get_tree().root.find_children(n, "", true, false)
	for c in l:
		if c is Control and c.is_visible_in_tree():
			return c
	return null


func wait_scene(n: String, limit := 90.0) -> bool:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < limit * 1000:
		if scene() and scene().name == n and not Router.busy:
			return true
		await get_tree().process_frame
	return false


func _run() -> void:
	get_window().size = Vector2i(1560, 720) # headless windows start tiny
	await get_tree().process_frame
	await get_tree().process_frame
	GameState.hero_id = "striker"
	Settings.values.layout = {}
	GameState.stats = {"eliminations": 0, "moving_eliminations": 0, "hits": 0, "shots": 0, "damage": 0}
	if OS.has_environment("QUALITY"):
		Settings.set_value("quality", int(OS.get_environment("QUALITY")))
	get_tree().change_scene_to_file("res://scenes/startup.tscn")
	await get_tree().scene_changed
	check(scene().name == "Startup", "startup screen opens")
	await wait(1.3)
	await shot("01_startup")
	check(await wait_scene("Lobby"), "startup loads the lobby")
	await _lobby()
	await _arena()
	print("RESULT  %d passed, %d failed" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)


func _lobby() -> void:
	var stage: LobbyStage = scene().stage
	await wait(0.8)
	await shot("02_lobby")
	var a := stage.hero_root.rotation.y
	var c := get_viewport().get_visible_rect().size * Vector2(0.5, 0.45)
	touch(0, c, true)
	for i in 12:
		drag(0, c + Vector2(12 * i, 0), Vector2(12, 0))
		await get_tree().process_frame
	touch(0, c, false)
	await get_tree().process_frame
	check(absf(stage.hero_root.rotation.y - a) > 0.3, "swipe rotates the hero")
	var b := ui("Inspect")
	await tap(b.get_global_rect().get_center())
	check(stage.inspecting, "inspection mode opens")
	stage.change_zoom(0.8)
	stage.hero_root.rotation.y = 0.35
	stage._spin_vel = 0.0
	await wait(1.0)
	await shot("03_inspect")
	await tap(ui("Back").get_global_rect().get_center())
	check(not stage.inspecting, "inspection mode closes")
	await wait(0.4)
	for n in ["Modes", "Missions", "Inventory"]:
		await tap(ui(n).get_global_rect().get_center())
		await wait(0.3)
		check(ui("Close") != null, n + " panel opens")
		if n == "Missions":
			await shot("04_" + n.to_lower())
		await tap(ui("Close").get_global_rect().get_center())
		await wait(0.1)
	await tap(ui("SettingsButton").get_global_rect().get_center())
	await wait(0.3)
	await shot("05_settings")
	var fov0: float = Settings.get_value("fov")
	Settings.set_value("fov", 80.0)
	var values := Settings.values.duplicate()
	Settings.values = Settings.DEFAULTS.duplicate()
	Settings.load_from_disk()
	check(Settings.values == values and Settings.get_value("fov") == 80.0, "settings are saved and restored")
	Settings.set_value("fov", fov0)
	await tap(ui("Done").get_global_rect().get_center())
	await wait(0.2)
	GameState.mode_id = "training"
	await tap(ui("Play").get_global_rect().get_center())
	check(await wait_scene("VineArena"), "PLAY enters the Training Ground")


func _arena() -> void:
	var ar := scene()
	var p: Player = ar.player
	ar.training.clear_enemies() # movement checks need quiet; hero_test covers the robots
	var ct: TouchControls = ar.hud.controls
	await physics(40)
	check(p.is_on_floor(), "player stands on the ground")
	await shot("06_arena")
	var targets: Array = ar.get_children().filter(func(n: Node) -> bool: return n is TrainingTarget)
	check(targets.filter(func(t: TrainingTarget) -> bool: return not t.moving).size() == 10, "10 stationary targets")
	check(targets.filter(func(t: TrainingTarget) -> bool: return t.moving).size() == 5, "5 moving targets")
	var m: TrainingTarget = targets.filter(func(t: TrainingTarget) -> bool: return t.moving)[0]
	var mp := m.position
	await physics(40)
	check(m.position.distance_to(mp) > 0.3, "moving targets move")

	# --- run, sprint, multi-touch
	var j := ct.joystick_home()
	touch(0, j, true)
	drag(0, j + Vector2(0, -86), Vector2(0, -86))
	await physics(45)
	var v := Vector2(p.velocity.x, p.velocity.z).length()
	check(absf(v - 6.0) < 0.25, "run speed is 6 m/s (measured %.2f)" % v)
	touch(1, ct.button_position("sprint"), true)
	await physics(1)
	touch(1, ct.button_position("sprint"), false)
	await physics(40)
	v = Vector2(p.velocity.x, p.velocity.z).length()
	check(absf(v - 9.0) < 0.3, "sprint speed is 9 m/s (measured %.2f)" % v)
	await shot("07_sprint")
	var yaw := p.rig.yaw
	var look := get_viewport().get_visible_rect().size * Vector2(0.6, 0.35)
	touch(2, look, true)
	touch(3, ct.button_position("attack"), true)
	touch(4, ct.button_position("jump"), true)
	for i in 14:
		drag(2, look + Vector2(6 * i, 0), Vector2(6, 0))
		await physics(1)
	var air := not p.is_on_floor()
	v = Vector2(p.velocity.x, p.velocity.z).length()
	check(air and v > 3.0 and absf(p.rig.yaw - yaw) > 0.2 and p.abilities.primary.ammo < 10, "move + aim + jump + attack at the same time")
	for i in 5:
		touch(i, Vector2.ZERO, false)
	await physics(70)
	check(p.is_on_floor(), "lands after jumping")

	# --- crouch and view switch
	await tap(ct.button_position("crouch"))
	await physics(30)
	check(p.crouching and p._shape.height < 1.3, "crouch lowers the hero")
	await shot("08_crouch")
	await tap(ct.button_position("crouch"))
	await physics(30)
	check(not p.crouching, "stands up again")
	await tap(ct.button_position("view"))
	await physics(20)
	check(p.rig.first_person, "switch to first person")
	p.respawn()
	await physics(20)
	await shot("09_first_person")
	await tap(ct.button_position("view"))
	await physics(10)
	check(not p.rig.first_person, "switch back to third person")

	# --- combat
	var t: TrainingTarget = targets[6]
	p.global_position = Vector3(-4, 0.2, 19)
	p.reset_physics_interpolation()
	p.velocity = Vector3.ZERO
	p.abilities.primary.reset()
	await physics(12)
	await _aim(p, t.global_position + Vector3.UP * 1.2)
	touch(3, ct.button_position("attack"), true)
	await physics(8)
	await shot("10_attack")
	var hp := t.health.health
	var guard := 0
	while t.health.health == hp and guard < 90:
		guard += 1
		await physics(1)
	check(is_equal_approx(hp - t.health.health, 35.0), "one Fire Orb deals 35 damage")
	await physics(2)
	await shot("11_hit")
	guard = 0
	while t.health.is_alive() and guard < 240:
		guard += 1
		await physics(1)
	touch(3, Vector2.ZERO, false)
	check(not t.health.is_alive(), "target is eliminated")
	await physics(4)
	await shot("12_elimination")
	check(ar.eliminations >= 1 and GameState.stats.eliminations >= 1, "elimination is counted")
	await wait(3.6)
	check(t.health.is_alive() and t.health.health == TrainingTarget.HEALTH, "target respawns")

	# --- recharge
	p.abilities.primary.reset()
	await _aim(p, p.global_position + Vector3(0, 12, -30))
	touch(3, ct.button_position("attack"), true)
	guard = 0
	while not p.abilities.primary.is_recharging() and guard < 400:
		guard += 1
		await physics(1)
	touch(3, Vector2.ZERO, false)
	check(p.abilities.primary.ammo == 0 and p.abilities.primary.is_recharging(), "empty after 10 shots, recharge starts")
	var ticks := 0
	while p.abilities.primary.is_recharging() and ticks < 300:
		ticks += 1
		await physics(1)
	check(absf(ticks / 60.0 - 1.8) < 0.06 and p.abilities.primary.ammo == 10, "recharge takes 1.8 s (measured %.2f)" % (ticks / 60.0))

	# --- stairs, wall camera, building interior
	ar.training.clear_enemies()
	await _walk_test(p, Vector3(52, 2.3, -7.6), 0.0, 1.9, 5.5, "climbs the Sky Deck stairs")
	await shot("13_sky_deck")
	await _walk_test(p, Vector3(6.4, 2.4, -65.6), -PI / 2, 2.0, 5.8, "climbs the Training Centre stairs")
	p.global_position = Vector3(-10, 2.4, -58)
	p.reset_physics_interpolation()
	p.velocity = Vector3.ZERO
	p.rig.yaw = PI / 2
	p.rig.pitch = 0
	await physics(30)
	await shot("14_interior")
	p.global_position = Vector3(0, 2.4, -48.9)
	p.reset_physics_interpolation()
	p.global_position = Vector3(6, 2.4, -47.2)
	p.reset_physics_interpolation()
	p.rig.yaw = PI
	await physics(30)
	var q := PhysicsRayQueryParameters3D.create(p.global_position + Vector3.UP * 1.6, p.rig.camera.global_position, 1)
	check(p.get_world_3d().direct_space_state.intersect_ray(q).is_empty(), "camera never ends up behind a wall")
	for s: Array in [["15_range", Vector3(-58, 0.6, 71), 0.0, 0.0], ["16_yard", Vector3(48, 0.2, 66), -0.7, 0.05], ["17_overview", Vector3(-88, 25.2, -84), -2.3, 0.18], ["18_pond", Vector3(60, 6.5, -70), -1.2, 0.05], ["19_hangar", Vector3(-46, 1.4, -5), 1.45, 0.0]]:
		p.global_position = s[1]
		p.velocity = Vector3.ZERO
		p.reset_physics_interpolation()
		p.rig.yaw = s[2]
		p.rig.pitch = -s[3]
		await physics(35)
		await shot(s[0])

	# --- damage, elimination, respawn
	p.global_position = Vector3(140.8, ar.height_at(140.8, 0) + 0.3, 0)
	p.reset_physics_interpolation()
	await physics(12)
	check(p.health.health < 450.0 and p.health.health > 0.0, "energy fence damages the hero")
	p.global_position = Vector3(0, 0.3, 32)
	p.reset_physics_interpolation()
	p.health.take_damage(1000)
	await physics(30)
	await shot("20_eliminated")
	check(not p.health.is_alive(), "hero can be eliminated")
	await wait(3.4)
	check(p.health.is_alive() and p.health.health == 450.0, "hero respawns with 450 HP")

	# --- pause, settings, return
	await tap(ct.button_position("pause"))
	await wait(0.3)
	check(get_tree().paused, "pause stops the game")
	await shot("21_pause")
	await tap(ui("Resume").get_global_rect().get_center())
	await wait(0.2)
	check(not get_tree().paused, "resume continues the game")
	if OS.has_environment("PERF"):
		await _perf(p)
	await tap(ct.button_position("pause"))
	await wait(0.3)
	await tap(ui("ReturnToLobby").get_global_rect().get_center())
	check(await wait_scene("Lobby"), "return to lobby works")


func _aim(p: Player, at: Vector3) -> void:
	for i in 12:
		var d := at - p.rig.camera.global_position
		p.rig.yaw = atan2(-d.x, -d.z)
		p.rig.pitch = asin(d.normalized().y)
		await physics(1)
		await get_tree().process_frame


func _walk_test(p: Player, from: Vector3, yaw: float, secs: float, need_y: float, what: String) -> void:
	p.global_position = from
	p.reset_physics_interpolation()
	p.velocity = Vector3.ZERO
	p.rig.yaw = yaw
	p.rig.pitch = 0.0
	await physics(10)
	var ct: TouchControls = scene().hud.controls
	var j := ct.joystick_home()
	touch(0, j, true)
	drag(0, j + Vector2(0, -88), Vector2(0, -88))
	await physics(int(secs * 60))
	touch(0, j, false)
	check(p.global_position.y > need_y, "%s (height %.1f m)" % [what, p.global_position.y])


func _perf(p: Player) -> void:
	p.respawn()
	await physics(30)
	print("PERF  draw calls %d, primitives %d, video memory %.0f MB" % [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0])
