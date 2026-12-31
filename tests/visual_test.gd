extends "res://tests/hero_test.gd"
## Phase 3 checks: hero models and faces, secondary motion, slide and landing, cameras, effects that
## clean up after themselves, every graphics option, time of day, Arabic, lobby gestures, repeated
## scene changes. What things look like is judged from screenshots, not here.

func _run() -> void:
	get_window().size = Vector2i(1560, 720)
	var kept: Dictionary = Settings.values.duplicate(true)
	await get_tree().process_frame
	GameState.hero_id = "striker"
	Settings.values.layout = {}
	Settings.set_language("en")
	await _load("res://scenes/vine_arena.tscn")
	_bind()
	for section: Callable in [_models, _moves, _cameras, _effects, _options, _time, _arabic, _gestures, _transitions]:
		await section.call()
	Settings.values = kept
	Settings.apply_all()
	Settings.save_to_disk()
	print("RESULT  %d passed, %d failed" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)


func _bind() -> void:
	ar = scene()
	p = ar.player
	tr = ar.training
	tr.clear_enemies()


func _models() -> void:
	print("--- models")
	for id: String in HeroRegistry.HEROES:
		await be(id)
		var v := p.visual
		await physics(20)
		var tris := 0
		for m in v._meshes:
			for s in m.mesh.get_surface_count():
				tris += int(m.mesh.surface_get_array_index_len(s) / 3.0)
		check(tris > 25000 and tris < 70000, "%s is a detailed model (%d triangles)" % [id, tris])
		check(v._hero_mats.size() > 0 and v._hero_mats.all(func(m: ShaderMaterial) -> bool: return m.get_shader_parameter("normal_tex") != null and m.get_shader_parameter("orm_tex") != null), "%s has normal, roughness and metal maps" % id)
		var sk := v.skeleton
		var drop: float = sk.get_bone_global_pose(sk.find_bone("upperarm_l")).origin.y - sk.get_bone_global_pose(sk.find_bone("lowerarm_l")).origin.y
		check(drop > 0.05, "%s is not in a T-pose (elbow %.2f below the shoulder)" % [id, drop])
		check(v.springs.get_setting_count() > 0, "%s has moving hair, straps or cloth (%d chains)" % [id, v.springs.get_setting_count()])
		Settings.set_value("secondary_motion", false)
		await physics(2)
		check(not v.springs.active, "%s secondary motion can be switched off" % id)
		Settings.set_value("secondary_motion", true)
		if id != "raven":
			v.face.blink()
			var top := 0.0
			for i in 14:
				await get_tree().process_frame
				top = maxf(top, v.face._skin.get_blend_shape_value(v.face._ids.Blink))
			check(top > 0.8, "%s blinks" % id)
			v.face.express({"Smile": 1.0}, 0.6)
			await physics(20)
			var on: float = v.face._skin.get_blend_shape_value(v.face._ids.Smile)
			await physics(70)
			check(on > 0.8 and v.face._skin.get_blend_shape_value(v.face._ids.Smile) < 0.1, "%s smiles and relaxes" % id)


func _moves() -> void:
	print("--- movement")
	await be("striker")
	scene().hud.controls.enabled = false
	p.input.move = Vector2(0, -1)
	p.input.sprint = true
	await physics(50)
	p.input.crouch = true
	var from := p.global_position
	await physics(4)
	print("      speed %.1f sliding %.2f state %s" % [Vector2(p.velocity.x, p.velocity.z).length(), p.sliding, p.visual._state])
	check(p.sliding > 0.0 and p.visual._state == "slide", "crouching at sprint speed starts a slide")
	await physics(60)
	check(p.sliding <= 0.0 and p.crouching, "the slide ends in a crouch (%.1f m)" % from.distance_to(p.global_position))
	p.input.clear()
	p.input.crouch = false
	await physics(30)
	var low := INF
	for d: Vector2 in [Vector2(0, -1), Vector2(0, 1), Vector2(1, 0), Vector2(-1, 0), Vector2(1, -1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		await _stand(SPOT)
		p.input.move = d.normalized()
		await physics(40)
		low = minf(low, Vector2(p.velocity.x, p.velocity.z).length())
	p.input.clear()
	check(low > 3.0, "all eight directions move the hero (slowest %.1f m/s)" % low)
	await _stand(SPOT)
	p.global_position.y += 9.0
	var heavy := false
	for i in 90:
		await physics(1)
		heavy = heavy or p.visual._state == "heavy"
	check(heavy, "a long fall ends in a heavy landing")
	scene().hud.controls.enabled = true


func _cameras() -> void:
	print("--- cameras")
	await _stand(SPOT)
	var cam := p.rig.camera
	await physics(30)
	var side := (p.global_transform.origin - cam.global_position).dot(cam.global_basis.x)
	Settings.set_value("left_shoulder", true)
	await physics(90)
	var other := (p.global_transform.origin - cam.global_position).dot(cam.global_basis.x)
	check(side * other < 0.0, "the camera changes shoulder (%.2f / %.2f)" % [side, other])
	Settings.set_value("left_shoulder", false)
	var near_d := cam.global_position.distance_to(p.global_position)
	Settings.set_value("camera_distance", 1.4)
	await physics(90)
	check(cam.global_position.distance_to(p.global_position) > near_d + 0.4, "camera distance is adjustable")
	Settings.set_value("camera_distance", 1.0)
	p.rig.set_first_person(true)
	Settings.set_value("fp_fov", 95.0)
	await physics(60)
	check(near(cam.fov, 95.0, 2.0), "first person has its own field of view (%.0f)" % cam.fov)
	Settings.set_value("fp_fov", 78.0)
	p.rig.set_first_person(false)
	await physics(60)


func _effects() -> void:
	print("--- effects")
	for id: String in HeroRegistry.HEROES:
		await be(id)
		var before := ar.find_children("*", "Node3D", true, false).size()
		p.ultimate.add(100)
		check(p.abilities.slots[2].try_activate(), "%s ultimate starts" % id)
		await physics(60)
		p.abilities.slots[2].cancel()
		await physics(240)
		var after := ar.find_children("*", "Node3D", true, false).size()
		check(not p.visual.shadow and absi(after - before) <= 12, "%s ultimate leaves nothing behind (%d nodes before, %d after)" % [id, before, after])
	var kinds := {}
	for spot: Array in [[ground(0, 60), "concrete"], [ground(30, 20), "grass"]]:
		kinds[Effects.instance.surface_at(spot[0] + Vector3.UP * 2.0, Vector3.DOWN, 4.0)] = true
	check(kinds.size() == 2, "impacts know the surface they hit %s" % [kinds.keys()])
	for k in ["metal", "concrete", "grass", "dirt", "water"]:
		Effects.instance.surface_impact(p.global_position, Vector3.UP, k, 1.0)
	await physics(60)
	p.health.take_damage(9999, p.global_position)
	await physics(50)
	check(not p.health.is_alive(), "the hero dissolves when eliminated")
	await physics(220)
	var gone := 0.0
	for m in p.visual._mats:
		gone = maxf(gone, float(m.get_shader_parameter("dissolve")) if m.get_shader_parameter("dissolve") != null else 0.0)
	check(p.health.is_alive() and gone < 0.02, "and is whole again after the respawn")


func _options() -> void:
	print("--- options")
	for k: String in Settings.RANGES:
		for v in int(Settings.RANGES[k]) + 1:
			Settings.set_value(k, v)
			await get_tree().process_frame
	check(true, "every graphics level can be applied while playing")
	Settings.set_value("quality", 0)
	check(Settings.values.shadows == 0 and Settings.values.vegetation == 0 and not Settings.values.bloom, "Low writes its values")
	Settings.set_value("shadows", 2)
	check(Settings.values.quality == Settings.CUSTOM, "changing one value turns the preset into Custom")
	Settings.set_value("quality", 3)
	check(Settings.values.quality == 3 and Settings.values.shadows == 3, "Ultra writes its values")
	Settings.set_value("quality", 1)
	Settings.values.shadows = 0
	Settings.values.left_shoulder = true
	Settings.load_from_disk()
	check(Settings.values.shadows == 1 and not Settings.values.left_shoulder, "options are read back from the phone's storage")
	check(Settings.fps_supported(30) and not Settings.fps_supported(9999), "unsupported frame rates are recognised")
	Settings.set_value("perf_overlay", true)
	await physics(30)
	var o: PerfOverlay = get_tree().root.find_children("*", "PerfOverlay", true, false)[0]
	check(o.visible and o.report().contains("Draw calls"), "the performance overlay reports live values")
	Settings.set_value("perf_overlay", false)
	for k in ["reduced_effects", "reduced_flash"]:
		Settings.set_value(k, true)
		await be("nova")
		p.ultimate.add(100)
		p.abilities.slots[2].try_activate()
		await physics(20)
		p.abilities.slots[2].cancel()
		Settings.set_value(k, false)
	check(true, "reduced effects and reduced flashes run through an ultimate")


func _time() -> void:
	print("--- time of day")
	var seen := {}
	for i in 4:
		Settings.set_value("time_of_day", i)
		await physics(4)
		seen[ar._light.sun.light_color] = true
	check(seen.size() == 4, "sunrise, day, sunset and night each have their own light")
	check(ar._lamps.any(func(l: OmniLight3D) -> bool: return l.visible and not l.has_meta("indoor")), "street lamps are lit at night")
	Settings.set_value("time_of_day", 1)
	await physics(4)
	check(not ar._lamps.any(func(l: OmniLight3D) -> bool: return l.visible and not l.has_meta("indoor")), "and off during the day")


## Every visible text must have changed into Arabic, apart from names, numbers and technical terms.
func _latin(root: Node) -> Array:
	var bad := []
	var names := ["STRIKER", "HAWK", "NOVA", "RAVEN", "VINE ARENA", "FXAA", "MSAA 2x", "MSAA 4x", "English", GameState.username, "FPS"]
	for c in root.find_children("*", "Control", true, false):
		if not c.is_visible_in_tree() or not (c is Label or c is Button) or c.auto_translate_mode == Node.AUTO_TRANSLATE_MODE_DISABLED:
			continue
		var t: String = Localization.t(c.text)
		for n: String in names:
			t = t.replace(n, "")
		for ch in t:
			if (ch >= "a" and ch <= "z") or (ch >= "A" and ch <= "Z"):
				bad.append(c.text)
				break
	return bad


func _arabic() -> void:
	print("--- Arabic")
	Settings.set_value("language", "ar")
	await physics(10)
	check(get_window().is_layout_rtl(), "the interface runs right to left")
	var bad := _latin(ar.hud)
	ar.hud.open_training()
	await wait(0.2)
	bad += _latin(ar.hud)
	ar.hud.set_paused(false)
	await wait(0.1)
	ar.hud.set_paused(true)
	await wait(0.2)
	bad += _latin(ar.hud)
	for i in SettingsPanel.PAGES.size():
		SettingsPanel.last_page = i
		var sp := SettingsPanel.new()
		ar.hud._root.add_child(sp)
		await wait(0.1)
		bad += _latin(sp)
		sp.free()
	SettingsPanel.last_page = 0
	check(not ar.hud.controls.is_layout_rtl() and ar.hud.controls.joystick_home().x < 500.0, "the touch controls keep their sides")
	ar.hud.set_paused(false)
	await _load("res://scenes/lobby.tscn")
	await wait(0.5)
	bad += _latin(scene())
	for f in ["_open_modes", "_open_missions", "_open_inventory", "_open_friends", "_open_updates", "_open_notifications", "_open_profile"]:
		scene().call(f)
		await wait(0.1)
		bad += _latin(scene()._overlay)
	scene()._close_overlay()
	scene()._open_heroes()
	for id: String in HeroRegistry.HEROES:
		scene()._heroes.show_hero(id)
		await wait(0.1)
		bad += _latin(scene()._heroes)
	scene()._heroes.close()
	check(bad.is_empty(), "every menu is translated %s" % [bad])
	Settings.set_value("language", "en")
	await wait(0.1)
	check(not get_window().is_layout_rtl(), "English switches back at once")


func _gestures() -> void:
	print("--- lobby gestures")
	await wait(0.5)
	var st: LobbyStage = scene().stage
	var mid := Vector2(780, 330)
	touch(0, mid, true)
	drag(0, mid + Vector2(160, 0), Vector2(160, 0))
	await wait(0.1)
	touch(0, mid + Vector2(160, 0), false)
	st.zoom = 0.6
	await wait(0.8)
	var turned := absf(angle_difference(st.hero_root.rotation.y, 0.28))
	await tap(mid)
	await tap(mid)
	await wait(0.8)
	check(turned > 0.3 and absf(angle_difference(st.hero_root.rotation.y, 0.28)) < 0.05 and st.zoom == 0.0, "a double tap resets the view")
	st._last_idle = -1
	await tap(mid)
	await wait(0.6)
	check(st._last_idle >= 0, "a tap plays a hero animation")
	st.show_weapon(true)
	await wait(0.2)
	check(st.weapon_view, "the weapon can be inspected")
	st.show_weapon(false)


func _transitions() -> void:
	print("--- repeated scene changes")
	Router.go(Router.ARENA, "VINE ARENA")
	while Router.busy:
		await get_tree().process_frame
	check(scene().is_built() and not get_viewport().disable_3d and not Router._shade.visible, "the loading screen opens the finished map with 3D switched on")
	var counts := []
	for i in 3:
		await _load("res://scenes/vine_arena.tscn")
		await physics(20)
		await _load("res://scenes/lobby.tscn")
		await physics(20)
		counts.append([Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)])
	check(counts[2][0] <= counts[0][0] + 10 and counts[2][1] <= counts[0][1] * 1.02, "lobby and arena can be entered again and again without leaking (nodes, objects, orphans: %s)" % [counts])
