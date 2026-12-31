extends "res://tests/capture.gd"
## Phase 2 review shots: hero menu, each hero in play, abilities, ultimates, training menu.

func _run() -> void:
	var only := OS.get_environment("ONLY")
	GameState.hero_id = "striker"
	Settings.values.time_of_day = 1
	Settings.use_preset(int(OS.get_environment("QUALITY")) if OS.has_environment("QUALITY") else 2)
	Settings.set_language(OS.get_environment("GAMELANG") if OS.has_environment("GAMELANG") else "en")
	RenderingServer.render_loop_enabled = false
	if only == "" or only.contains("menu"):
		await _menu()
	if only.contains("edit"):
		get_tree().change_scene_to_file("res://scenes/lobby.tscn")
		await get_tree().scene_changed
		await frames(70)
		scene()._root.add_child(LayoutEditor.new())
		await frames(10)
		for a in [HeroRegistry.hero("striker").primary, HeroRegistry.hero("striker").abilities[2]]:
			print(a.icon.resource_path, a.icon.get_size(), a.icon.get_class(), a.icon.get_image().get_pixel(1, 1))
		await snap("e_layout", 10)
	elif only != "menu":
		get_tree().change_scene_to_file("res://scenes/vine_arena.tscn")
		await get_tree().scene_changed
		while not scene().is_built():
			await get_tree().process_frame
		for id: String in HeroRegistry.HEROES:
			if only == "" or only.contains(id):
				await call("_" + id)
		if only == "" or only.contains("ui"):
			await _ui_shots()
	print("CAPTURE DONE")
	get_tree().quit()


func _menu() -> void:
	get_tree().change_scene_to_file("res://scenes/lobby.tscn")
	await get_tree().scene_changed
	await frames(70)
	for id: String in HeroRegistry.HEROES:
		scene()._open_heroes()
		scene()._heroes.show_hero(id)
		await frames(130)
		await snap("m_" + id, 4)
		if OS.has_environment("CLOSE"):
			scene().stage.zoom = 0.95
			scene().stage.framing = 0.0
			scene()._heroes.visible = false
			await frames(90)
			await snap("c_" + id, 4)
			scene().stage.show_weapon(true)
			await frames(60)
			await snap("w_" + id, 4)
		scene()._heroes.hero_selected.emit(id)
		scene()._heroes.close()
		await frames(70)
		await snap("l_" + id, 2)
	GameState.select_hero("striker")


var p: Player
var tr: TrainingGround

func _begin(id: String) -> Array:
	p = scene().player
	tr = scene().training
	p.equip(HeroRegistry.hero(id))
	tr.clear_enemies()
	tr.set_option("infinite_health", true)
	tr.set_option("no_cooldowns", true)
	await at(p, Vector3(0, scene().height_at(0, 30) + 0.1, 30), 0.0, -0.06, 20)
	var e := tr.spawn_enemy(Vector3(1.5, 0, 22), false)
	var f := tr.spawn_enemy(Vector3(-3.5, 0, 18), true)
	await physics(20)
	return [e, f]


## Draws the frames leading to the picture so particles and trails exist.
func act(n: String, lead: int, live := 5) -> void:
	await physics(lead)
	RenderingServer.render_loop_enabled = true
	await physics(live)
	await snap(n, 1)


func fire(n: int, keep := false) -> void:
	scene().hud.controls.enabled = false
	p.input.fire = true
	await physics(n)
	if not keep:
		p.input.fire = false


func _striker() -> void:
	var e := await _begin("striker")
	await _aim(p, e[0].center())
	await fire(22)
	await act("s_fire", 0)
	await at(p, Vector3(0, 1, 30), 0.0, -0.1, 25)
	p.abilities.slots[0].try_activate()
	await act("s_dash", 9)
	await physics(30)
	p.abilities.slots[1].try_activate()
	await act("s_ricochet", 6)
	p.ultimate.add(100)
	p.abilities.slots[2].try_activate()
	await act("s_ghost_start", 14)
	await at(p, Vector3(0, 1, 32), 0.3, -0.08, 40)
	p.input.move = Vector2(0.4, -1)
	await fire(10)
	await act("s_ghost", 8)
	p.rig.set_first_person(true)
	await fire(20)
	await act("s_ghost_fp", 2)
	p.rig.set_first_person(false)


func _hawk() -> void:
	var e := await _begin("hawk")
	await _aim(p, e[0].center())
	await fire(52, true)
	await act("h_draw", 1, 3)
	p.input.fire = false
	await act("h_release", 1, 3)
	await at(p, Vector3(26, scene().height_at(26, 38) + 0.1, 38), 0.0, 0.0, 20)
	await _aim(p, Vector3(26, 9, 25.2))
	p.abilities.slots[0].try_activate()
	await act("h_grapple", 14)
	await physics(80)
	await at(p, Vector3(0, 1, 30), 0.0, -0.1, 25)
	p.abilities.slots[1].try_activate()
	await act("h_scan", 30, 8)
	p.ultimate.add(100)
	p.abilities.slots[2].try_activate()
	await physics(40)
	await fire(28, true)
	await act("h_perfect", 1, 4)
	p.input.fire = false
	p.rig.set_first_person(true)
	await fire(45, true)
	await act("h_fp", 1, 3)
	p.input.fire = false
	await act("h_fp2", 1, 3)
	p.rig.set_first_person(false)


func _nova() -> void:
	var e := await _begin("nova")
	await _aim(p, e[0].center())
	await fire(16)
	await act("n_fire", 0, 4)
	p.abilities.slots[0].try_activate()
	await act("n_push", 8)
	await physics(30)
	p.abilities.slots[1].try_activate()
	await act("n_barrier", 40)
	p.abilities.slots[1].cancel()
	p.ultimate.add(100)
	p.abilities.slots[2].try_activate()
	await act("n_shield", 50)
	p.abilities.slots[2].dome.absorb(900, p.center() + Vector3(0, 2, -6))
	await act("n_shield_cracked", 4)
	p.rig.set_first_person(true)
	await fire(14)
	await act("n_fp", 0, 3)
	p.rig.set_first_person(false)


func _raven() -> void:
	var e := await _begin("raven")
	e[0].global_position = p.global_position + Vector3(0.2, 0.1, -2.6)
	await fire(3)
	await act("r_slash1", 7, 5)
	await fire(28)
	await act("r_slash2", 4, 5)
	p.abilities.primary.cancel()
	await physics(40)
	p.abilities.slots[1].try_activate()
	await act("r_deflect", 25)
	p.abilities.slots[1].cancel()
	await at(p, Vector3(0, 1, 32), 0.0, -0.06, 25)
	await _aim(p, e[1].center())
	p.abilities.slots[0].try_activate()
	await act("r_rush", 5)
	await physics(40)
	p.ultimate.add(100)
	p.abilities.slots[2].try_activate()
	await physics(50)
	await fire(8)
	await act("r_phantom", 4, 6)
	p.rig.set_first_person(true)
	await physics(20)
	await fire(8)
	await act("r_fp", 1, 4)
	p.rig.set_first_person(false)


func _ui_shots() -> void:
	await _begin("nova")
	await at(p, Vector3(0, 1, 46), 0.0, -0.1, 25)
	await snap("u_stations")
	await at(p, Vector3(18, 1, 50), 0.5, 0.05, 25)
	await snap("u_towers")
	scene().hud.open_training()
	await frames(12)
	await snap("u_training")
	scene().hud.set_paused(false)
	var ed := LayoutEditor.new()
	scene().hud._root.add_child(ed)
	await frames(12)
	await snap("u_layout", 14)
	ed.queue_free()
	p.equip(HeroRegistry.hero("raven"))
	tr.clear_enemies()
	p.rig.set_first_person(true)
	await physics(30)
	await snap("f_idle")
	await fire(4)
	for i in 5:
		await act("f_slash%d" % i, 1, 3)
	await physics(60)
	p.abilities.slots[1].try_activate()
	await act("f_deflect", 20)
	p.rig.set_first_person(false)
	p.equip(HeroRegistry.hero("nova"))
	tr.set_option("infinite_health", false)
	p.health.health = 90
	scene().hud.on_elimination(3, "Robot", 25)
	await frames(20)
	await snap("u_low")
