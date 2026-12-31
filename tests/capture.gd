extends "res://tests/smoke_test.gd"
## Renders review screenshots on slow software GPUs. Needs --fixed-fps 60 and SHOTS=<dir>.
## Drawing is disabled while the game advances (undrawn frames are nearly free).

func snap(n: String, frames := 3) -> void:
	RenderingServer.render_loop_enabled = true
	for i in frames:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [shots, n])
	print("SHOT ", n, "  draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), "  tris ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), "  vram MB ", int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0))
	RenderingServer.render_loop_enabled = false


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _run() -> void:
	var only := OS.get_environment("ONLY")
	Settings.values.time_of_day = 1
	Settings.use_preset(int(OS.get_environment("QUALITY")) if OS.has_environment("QUALITY") else 2)
	Settings.set_language(OS.get_environment("GAMELANG") if OS.has_environment("GAMELANG") else "en")
	RenderingServer.render_loop_enabled = false
	if only == "" or only.contains("startup"):
		get_tree().change_scene_to_file("res://scenes/startup.tscn")
		await get_tree().scene_changed
		await frames(80)
		await snap("01_startup")
	if only == "" or only.contains("lobby"):
		get_tree().change_scene_to_file("res://scenes/lobby.tscn")
		await get_tree().scene_changed
		await frames(70)
		await snap("02_lobby", 5)
		scene()._set_inspect(true)
		scene().stage.zoom = 0.85
		await frames(70)
		await snap("03_inspect")
		scene()._set_inspect(false)
		await frames(50)
		scene()._open_heroes()
		await frames(20)
		await snap("04_heroes")
		scene()._close_overlay()
		if scene()._heroes:
			scene()._heroes.close()
		await frames(20)
		scene()._open_settings()
		await frames(10)
		await snap("05_settings")
	if only == "" or only.contains("arena"):
		get_tree().change_scene_to_file("res://scenes/vine_arena.tscn")
		await get_tree().scene_changed
		while not scene().is_built():
			await get_tree().process_frame
		await _tour()
	print("CAPTURE DONE")
	get_tree().quit()


func at(p: Player, pos: Vector3, yaw: float, pitch := 0.0, n := 40) -> void:
	p.global_position = pos
	p.velocity = Vector3.ZERO
	p.reset_physics_interpolation()
	p.rig.yaw = yaw
	p.rig.pitch = pitch
	await physics(n)


func _tour() -> void:
	var p: Player = scene().player
	var ct: TouchControls = scene().hud.controls
	await physics(40)
	if OS.has_environment("VIEWS"):
		await _views(p)
		return
	await snap("06_arena", 5)
	var j := ct.joystick_home()
	touch(0, j, true)
	drag(0, j + Vector2(0, -130), Vector2(0, -130))
	await physics(50)
	await snap("07_sprint")
	drag(0, j + Vector2(80, -10), Vector2(80, 0))
	await physics(28)
	await snap("08_strafe")
	touch(0, j, false)
	await at(p, Vector3(-4, 0.2, 19), 0.0)
	var targets: Array = scene().get_children().filter(func(n: Node) -> bool: return n is TrainingTarget)
	await _aim(p, targets[6].global_position + Vector3.UP * 1.2)
	touch(3, ct.button_position("attack"), true)
	await physics(20)
	RenderingServer.render_loop_enabled = true
	await physics(7)
	await snap("10_attack", 1)
	var guard := 0
	while targets[6].health.is_alive() and guard < 200:
		guard += 1
		await physics(1)
	RenderingServer.render_loop_enabled = true
	await physics(4)
	await snap("12_elimination", 1)
	touch(3, Vector2.ZERO, false)
	await tap(ct.button_position("view"))
	await at(p, Vector3(5, 0.2, 14), 0.25)
	touch(3, ct.button_position("attack"), true)
	await physics(20)
	RenderingServer.render_loop_enabled = true
	await physics(5)
	await snap("09_first_person", 1)
	touch(3, Vector2.ZERO, false)
	await tap(ct.button_position("view"))
	await _views(p)
	scene().hud.set_paused(true)
	await frames(5)
	await snap("21_pause")


func _views(p: Player) -> void:
	for s: Array in [["13_sky_deck", Vector3(52, 6.1, -20), -1.2, -0.05], ["14_interior", Vector3(-10, 2.4, -58), -1.9, 0.0], ["15_range", Vector3(-58, 0.6, 71), 0.0, 0.0], ["16_yard", Vector3(48, 0.2, 66), -0.7, -0.05], ["17_overview", Vector3(-88, 25.2, -84), -2.3, -0.2], ["18_pond", Vector3(68, 6.5, -66), -0.95, -0.12], ["19_hangar", Vector3(-46, 1.4, -5), 1.45, 0.0], ["22_centre", Vector3(-13, 0.4, -24), -0.35, 0.05]]:
		if OS.has_environment("VIEWS") and not OS.get_environment("VIEWS").contains(String(s[0]).left(2)):
			continue
		await at(p, s[1], s[2], s[3])
		await snap(s[0])
	if OS.has_environment("VIEWS"):
		if OS.get_environment("VIEWS").contains("time"):
			for i in 4:
				if OS.has_environment("HOUR") and int(OS.get_environment("HOUR")) != i:
					continue
				Settings.values.time_of_day = i
				scene().apply_time()
				await at(p, Vector3(74, 6.0, -62), -0.95, -0.02)
				await snap("t_pond_%d" % i)
				await at(p, Vector3(-6, 0.3, 46), -0.12, 0.02)
				await snap("t_street_%d" % i)
		return
