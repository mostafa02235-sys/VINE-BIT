extends "res://tests/smoke_test.gd"
## Checks every hero against the Phase 2 numbers: primary, abilities, passive, ultimate,
## shields, deflection, robots, switching, HUD, layout editor and persistence.

var ar: Node
var p: Player
var tr: TrainingGround
const SPOT := Vector3(0, 0.3, 100) ## open road, far from every target


func _run() -> void:
	get_window().size = Vector2i(1560, 720)
	await get_tree().process_frame
	GameState.hero_id = "striker"
	Settings.values.layout = {}
	await _load("res://scenes/vine_arena.tscn")
	ar = scene()
	p = ar.player
	tr = ar.training
	tr.clear_enemies()
	await physics(30)
	for section: Callable in [_core, _striker, _hawk, _nova, _raven, _robots, _training, _lifecycle, _layout, _lobby_flow]:
		await section.call()
	print("RESULT  %d passed, %d failed" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)


func _load(path: String) -> void:
	get_tree().change_scene_to_file(path)
	await get_tree().scene_changed
	while not scene().is_built():
		await get_tree().process_frame


func near(a: float, b: float, tol := 0.6) -> bool:
	return absf(a - b) <= tol


## Fresh, stationary dummy that counts exact damage.
func dummy(at: Vector3, hp := 5000.0) -> TrainingTarget:
	var t := TrainingTarget.new()
	t.setup(at)
	t.hp = hp
	t.respawn_enabled = false
	ar.add_child(t)
	return t


func lost(t: TrainingTarget) -> float:
	return t.health.max_health - t.health.health


func be(id: String) -> void:
	p.equip(HeroRegistry.hero(id))
	await _stand(SPOT)


func _stand(at: Vector3, yaw := 0.0) -> void:
	p.global_position = Vector3(at.x, ar.height_at(at.x, at.z) + 0.05 if at.y < 1.0 else at.y, at.z)
	p.reset_physics_interpolation()
	p.velocity = Vector3.ZERO
	p.rig.yaw = yaw
	p.rig.pitch = 0.0
	await physics(6)
	await get_tree().process_frame


func aim(at: Vector3) -> void:
	await _aim(p, at)


func ground(x: float, z: float) -> Vector3:
	return Vector3(x, ar.height_at(x, z), z)


func ticks_until(f: Callable, limit := 600) -> int:
	var n := 0
	while not f.call() and n < limit:
		n += 1
		await physics(1)
	return n


func _core() -> void:
	print("--- core")
	for id: String in HeroRegistry.HEROES:
		var h := HeroRegistry.hero(id)
		var ok := h.abilities.size() == 3 and h.passive != null and h.primary != null and h.portrait != null and h.abilities[2].is_ultimate
		check(ok, "%s data is complete" % id)
	p.ultimate.setup(p.hero)
	check(p.ultimate.percent == 0.0, "ultimate starts at 0%")
	var t := dummy(ground(0, 92), 200.0)
	await physics(3)
	Combat.hit(t, 130.0, p, t.center())
	check(near(p.ultimate.percent, 10.0, 0.3), "damage charges the ultimate (130 of 1300 = 10%%, got %.1f)" % p.ultimate.percent)
	Combat.hit(t, 200.0, p, t.center())
	check(near(p.ultimate.percent, 10.0 + 5.4 + 8.0, 0.5), "elimination adds a bonus (got %.1f)" % p.ultimate.percent)
	var a := p.ultimate.percent
	await physics(120)
	check(near(p.ultimate.percent - a, 1.6, 0.15), "passive charge 0.8%/s")
	p.ultimate.add(500.0)
	check(p.ultimate.percent == 100.0, "charge is clamped at 100%")
	t.queue_free()


func _speeds(id: String) -> void:
	var h := HeroRegistry.hero(id)
	check(p.health.health == h.max_health, "%s spawns with %d HP" % [id, h.max_health])
	p.input.move = Vector2(0, -1)
	var ct: TouchControls = ar.hud.controls
	ct.enabled = false
	p.input.move = Vector2(0, -1)
	await physics(40)
	var run := Vector2(p.velocity.x, p.velocity.z).length()
	p.input.sprint = true
	await physics(40)
	var sprint := Vector2(p.velocity.x, p.velocity.z).length()
	p.input.clear()
	ct.enabled = true
	check(near(run, h.walk_speed, 0.1) and near(sprint, h.sprint_speed, 0.1), "%s speed %.1f / sprint %.1f m/s" % [id, run, sprint])


func _striker() -> void:
	print("--- STRIKER")
	await be("striker")
	await _speeds("striker")
	await _stand(SPOT)
	var t := dummy(ground(0, 90))
	await physics(3)
	await aim(t.center())
	var w := p.abilities.primary as MagazineWeapon
	var n := [0]
	var count := func() -> void: n[0] += 1
	w.activated.connect(count)
	for i in 120:
		w.hold(1.0 / 60.0)
		await physics(1)
		if w.ammo == 1:
			break
	w.activated.disconnect(count)
	await physics(30)
	check(near(lost(t), 35.0 * 9, 0.1), "9 fireballs deal 9 x 35 = 315 (got %d)" % lost(t))
	var o := p.abilities.passive as Overheat
	check(o.stacks == 9 and near(p.passive_attack_speed(), 1.18, 0.001), "Overheat: 9 hits = +18% attack speed")
	for i in 5:
		Combat.hit(t, 1.0, p, t.center())
	check(o.stacks == 10, "Overheat caps at +20%")
	await physics(228)
	check(o.stacks == 10, "Overheat holds for just under 4 s")
	await physics(20)
	check(o.stacks == 0, "Overheat resets after 4 s without a hit")
	# base fire rate without the passive
	w.reset()
	await _stand(SPOT, PI)
	p.rig.pitch = 0.5
	var used := 0
	for i in 121:
		w.hold(1.0 / 60.0)
		await physics(1)
	used = 10 - w.ammo
	check(used in [8, 9], "4 shots per second (%d in 2 s)" % used)
	t.queue_free()

	# Fire Dash
	await _stand(SPOT)
	var d1 := dummy(ground(0.4, 95))
	var d2 := dummy(ground(-0.5, 91))
	await physics(3)
	var from := p.global_position
	check(p.abilities.slots[0].try_activate(), "Fire Dash starts")
	await physics(24)
	var dist := Vector2(p.global_position.x - from.x, p.global_position.z - from.z).length()
	check(near(dist, 12.0, 1.0), "Fire Dash covers 12 m (got %.1f)" % dist)
	check(lost(d1) == 60.0 and lost(d2) == 60.0, "Fire Dash deals 60 once to each enemy crossed")
	check(near(p.abilities.slots[0].cooldown_left, 6.6, 0.3), "Fire Dash cooldown 7 s")
	check(not p.abilities.slots[0].try_activate(), "Fire Dash cannot be used on cooldown")
	d1.queue_free()
	d2.queue_free()
	# dash into a wall must stop at it
	p.abilities.reset()
	await _stand(Vector3(0, 2.3, -45.0), PI / 2)
	await _stand(Vector3(-3, 2.4, -60), PI / 2)
	p.abilities.slots[0].try_activate()
	await physics(24)
	check(p.global_position.x > -5.0, "Fire Dash stops at walls (x %.1f)" % p.global_position.x)

	# Ricochet
	p.abilities.reset()
	await _stand(SPOT)
	var rs: Array = []
	for q: Array in [[0, 90], [5, 86], [-3, 82], [4, 79]]:
		rs.append(dummy(ground(q[0], q[1])))
	await physics(3)
	await aim(rs[0].center())
	p.abilities.slots[1].try_activate()
	await physics(110)
	var total: float = rs.map(lost).reduce(func(a: float, b: float) -> float: return a + b, 0.0)
	check(near(total, 260.0, 0.1), "Ricochet: 4 hits x 65 = 260 (got %d)" % total)
	check(rs.filter(func(x: TrainingTarget) -> bool: return lost(x) > 0).size() >= 2, "Ricochet moves between enemies")
	for r: Node in rs:
		r.queue_free()

	# Shadow Ghost
	p.abilities.reset()
	check(not p.abilities.slots[2].try_activate(), "ultimate needs full charge")
	p.ultimate.add(100.0)
	await _stand(SPOT)
	check(p.abilities.slots[2].try_activate(), "Shadow Ghost activates at 100%")
	check(p.ultimate.percent == 0.0, "charge resets on activation")
	check(p.visual.shadow, "shadow form is visible")
	p.ultimate.add(50.0)
	check(p.ultimate.percent == 0.0, "no charge while the ultimate runs")
	p.input.move = Vector2(0, -1)
	ar.hud.controls.enabled = false
	await physics(40)
	check(near(Vector2(p.velocity.x, p.velocity.z).length(), 9.6, 0.15), "ghost speed 6 x 1.6 = 9.6 m/s")
	p.input.clear()
	ar.hud.controls.enabled = true
	var hp := p.health.health
	Combat.hit(p, 100.0, null, p.center())
	check(near(hp - p.health.health, 50.0, 0.1), "ghost takes half damage")
	await _stand(SPOT)
	t = dummy(ground(0, 90))
	await physics(3)
	await aim(t.center())
	for i in 30:
		w.hold(1.0 / 60.0)
		await physics(1)
	await physics(20)
	check(w.ammo == 10, "ghost has unlimited ammunition")
	check(lost(t) > 0 and is_zero_approx(fmod(lost(t), 55.0)), "ghost orbs deal 55")
	var left: float = p.abilities.slots[2].time_left
	await physics(int(left * 60) + 3)
	check(not p.abilities.slots[2].active and not p.visual.shadow and not p.effects.has("shadow_ghost"), "Shadow Ghost ends after 10 s and is cleaned up")
	t.queue_free()


func _hawk() -> void:
	print("--- HAWK")
	await be("hawk")
	await _speeds("hawk")
	await _stand(SPOT)
	var bow := p.abilities.primary as EnergyBow
	var n := 0
	while bow.charge < 1.0 and n < 100:
		bow.hold(1.0 / 60.0)
		n += 1
	check(near(n / 60.0, 0.8, 0.03), "full draw takes 0.8 s (got %.2f)" % (n / 60.0))
	bow.reset()
	var t := dummy(ground(0, 88))
	await physics(3)
	for c: Array in [[1.0, "body", 100.0], [0.0, "body", 40.0], [1.0, "head", 180.0]]:
		t.health.restore()
		await aim(t.head_position() + Vector3.UP * 0.05 if c[1] == "head" else t.center() - Vector3.UP * 0.1)
		bow.reset()
		await physics(14)
		bow.drawing = true
		bow.charge = c[0]
		bow.release()
		await physics(40)
		check(near(lost(t), c[2], 0.6), "arrow charge %d%% to the %s: %d damage (got %d)" % [c[0] * 100, c[1], c[2], lost(t)])
	t.queue_free()
	# arrow drop
	var arrow := Effects.instance.projectile("arrow", p, 0, Vector3(0, 40, 100), Vector3.FORWARD, {"damage": 1.0, "speed": 92.0, "gravity": 7.0, "radius": 0.06})
	await physics(30)
	check(arrow.global_position.y < 39.5, "arrows drop slightly (%.2f m after 0.5 s)" % (40.0 - arrow.global_position.y))
	# High Ground
	t = dummy(ground(0, 88))
	await physics(2)
	await _stand(Vector3(26, 11.4, 24))
	check(near(p.outgoing_damage(100.0, t), 115.0, 0.01), "High Ground: +15% from 5 m above")
	await _stand(SPOT)
	check(near(p.outgoing_damage(100.0, t), 100.0, 0.01), "no bonus on level ground")
	t.queue_free()
	# Grapple
	await _stand(Vector3(26, 0, 36), 0.0)
	await aim(Vector3(26, 9.0, 25.2))
	var y0 := p.global_position.y
	check(p.abilities.slots[0].try_activate(), "Grappling Arrow fires")
	check(near(p.abilities.slots[0].cooldown_left, 8.0, 0.1), "Grapple cooldown 8 s")
	await physics(80)
	check(p.global_position.y > y0 + 3.0, "Grapple pulls HAWK up (%.1f m)" % (p.global_position.y - y0))
	await _stand(Vector3(26, 0, 36), 0.0)
	p.abilities.reset()
	await physics(30)
	# must not end inside geometry: shoot at the tower base and check free space
	await aim(Vector3(26, 1.5, 24))
	p.abilities.slots[0].try_activate()
	await physics(90)
	check(not p.test_move(p.global_transform, Vector3.ZERO, null, 0.001, true) or p.global_position.distance_to(Vector3(26, p.global_position.y, 24)) > 1.2, "Grapple never pulls into solid geometry")
	p.abilities.reset()
	await _stand(SPOT, PI)
	await aim(p.global_position + Vector3(0, 40, 20))
	p.abilities.slots[0].try_activate()
	await physics(50)
	check(not p.abilities.slots[0].active and p.abilities.slots[0].cooldown_left < 1.6, "a missed grapple beyond 35 m only costs 1.5 s")
	# Scanner
	p.abilities.reset()
	await _stand(SPOT)
	var near_t := dummy(ground(6, 84))
	var far_t := dummy(ground(6, 52))
	await physics(3)
	await aim(ground(0, 86))
	p.abilities.slots[1].try_activate()
	await physics(40)
	var sc := p.abilities.slots[1] as ScannerArrow
	check(sc.revealed().has(near_t) and not sc.revealed().has(far_t), "Scanner reveals within 25 m only")
	await physics(370)
	check(sc.revealed().is_empty(), "reveal ends after 6 s")
	check(sc.data.cooldown == 14.0, "Scanner cooldown 14 s")
	near_t.queue_free()
	far_t.queue_free()
	# Perfect Aim
	p.abilities.reset()
	await _stand(SPOT)
	var a := dummy(ground(-3, 82))
	var b := dummy(ground(5, 78))
	await physics(3)
	p.ultimate.add(100.0)
	p.abilities.slots[2].try_activate()
	var pa := p.abilities.slots[2] as PerfectAim
	await physics(40)
	check(pa.target != null, "Perfect Aim acquires a visible target")
	var first := pa.target
	var off := rad_to_deg((-p.rig.look_basis().z).angle_to(first.center() - p.rig.camera.global_position))
	check(off < 6.0, "aim is guided to the target (%.1f degrees off)" % off)
	check(near(bow.draw_time(), 0.5, 0.001), "draw is 60% faster")
	check(pa.switch_target(1) or pa.switch_target(-1), "target can be switched")
	check(pa.target != first, "a different target is locked")
	var hid := dummy(Vector3(3, 2.1, -58)) # inside the Training Centre
	await physics(3)
	await _stand(Vector3(3, 0, -30))
	check(not pa.valid(hid), "never locks through walls")
	var far := dummy(Vector3(0, 30, -30))
	await physics(2)
	far.global_position = p.global_position + Vector3(0, 20, 101)
	check(not pa.valid(far), "never locks beyond 100 m")
	await physics(480)
	check(not pa.active and pa.target == null, "Perfect Aim ends after 8 s")
	for x: Node in [a, b, hid, far]:
		x.queue_free()


func _nova() -> void:
	print("--- NOVA")
	await be("nova")
	await _speeds("nova")
	await _stand(SPOT)
	var w := p.abilities.primary as MagazineWeapon
	var t := dummy(ground(0, 90))
	await physics(3)
	await aim(t.center())
	var ticks := 0
	while w.ammo > 0 and ticks < 300:
		w.hold(1.0 / 60.0)
		ticks += 1
		await physics(1)
	check(near(ticks / 60.0, 1.8, 0.07), "10 shots at 5 per second (%.2f s)" % (ticks / 60.0))
	ticks = await ticks_until(func() -> bool: return not w.is_recharging())
	check(near(ticks / 60.0, 1.5, 0.05), "reload takes 1.5 s (%.2f)" % (ticks / 60.0))
	check(near(lost(t), 300.0, 0.1), "10 shots x 30 = 300 (got %d)" % lost(t))
	t.queue_free()
	# Energy Push
	var bot := tr.spawn_enemy(Vector3(3, 0, 97))
	var out := dummy(ground(0, 90.5))
	await physics(12)
	bot.global_position = ground(3, 97) + Vector3.UP * 0.1
	await physics(1)
	var d0 := bot.global_position.distance_to(p.global_position)
	check(p.abilities.slots[0].try_activate(), "Energy Push fires")
	check(near(200.0 - bot.health.health, 70.0, 0.1), "Energy Push deals 70")
	check(lost(out) == 0.0, "nothing beyond 8 m is hit")
	await physics(25)
	check(bot.global_position.distance_to(p.global_position) > d0 + 2.0, "enemies are pushed away (+%.1f m)" % (bot.global_position.distance_to(p.global_position) - d0))
	check(p.abilities.slots[0].data.cooldown == 9.0, "Energy Push cooldown 9 s")
	tr.clear_enemies()
	out.queue_free()
	await physics(3)
	# Pink Barrier
	p.health.restore()
	await _stand(SPOT)
	p.abilities.slots[1].try_activate()
	var pb := p.abilities.slots[1] as PinkBarrier
	await physics(20)
	var foe := dummy(ground(0, 80))
	await physics(2)
	Effects.instance.projectile("enemy_bolt", foe, 1, p.center() + Vector3(0, 0, -12), Vector3(0, 0, 1), {"damage": 30.0, "speed": 26.0, "radius": 0.14})
	await physics(40)
	check(near(pb.barrier.health.health, 370.0, 0.1) and p.health.health == 750.0, "Barrier absorbs an enemy bolt (400 -> %d)" % pb.barrier.health.health)
	await aim(foe.center())
	w.hold(1.0 / 60.0)
	await physics(35)
	check(lost(foe) == 30.0, "NOVA shoots through her own barrier")
	check(near(pb.time_left, 6.0 - 1.9, 0.5), "Barrier lasts 6 s")
	pb.barrier.absorb(1000.0, pb.barrier.center())
	await physics(3)
	check(not pb.active, "Barrier breaks at 0 HP")
	# Energy Recovery
	p.abilities.reset()
	Combat.hit(p, 200.0, null, p.center())
	await physics(288)
	check(near(p.health.health, 550.0, 0.1), "no regeneration before 5 s")
	await physics(72)
	check(p.health.health > 555.0, "regenerates after 5 s")
	var h0 := p.health.health
	await physics(60)
	check(near(p.health.health - h0, 15.0, 0.5), "15 HP per second (got %.1f)" % (p.health.health - h0))
	# Absolute Shield
	p.health.restore()
	p.ultimate.add(100.0)
	p.abilities.slots[2].try_activate()
	var sh := p.abilities.slots[2] as AbsoluteShield
	await physics(5)
	check(sh.dome.radius == 7.0 and sh.dome.health.health == 1500.0, "dome: 7 m, 1500 HP")
	Effects.instance.projectile("enemy_bolt", foe, 1, p.center() + Vector3(0, 0, -14), Vector3(0, 0, 1), {"damage": 30.0, "speed": 26.0, "radius": 0.14})
	await physics(45)
	check(near(sh.dome.health.health, 1470.0, 0.1) and p.health.health == 750.0, "dome blocks incoming projectiles")
	Combat.hit(p, 40.0, foe, p.center())
	check(near(sh.dome.health.health, 1430.0, 0.1) and p.health.health == 750.0, "dome blocks attacks from outside")
	var ally := Ally.new()
	ar.add_child(ally)
	ally.global_position = p.global_position + Vector3(3, 0, 0)
	Combat.hit(ally, 40.0, foe, ally.center())
	check(ally.health.health == 100.0, "teammates inside are protected")
	var l0 := lost(foe)
	Effects.instance.projectile("bolt", ally, 0, ally.center(), (foe.center() - ally.center()).normalized(), {"damage": 30.0, "speed": 75.0, "radius": 0.1})
	await physics(35)
	check(lost(foe) == l0 + 30.0, "teammates can shoot out")
	ally.global_position = p.global_position + Vector3(20, 0, 0)
	Combat.hit(ally, 40.0, foe, ally.center())
	check(ally.health.health == 60.0, "teammates outside are not protected")
	check(not sh.gauge().is_empty(), "HUD shows shield health")
	sh.dome.absorb(2000.0, sh.dome.global_position)
	await physics(40)
	check(not sh.active and get_tree().get_nodes_in_group("domes").is_empty(), "dome shatters at 0 HP")
	ally.queue_free()
	foe.queue_free()


func _raven() -> void:
	print("--- RAVEN")
	await be("raven")
	await _speeds("raven")
	await _stand(SPOT)
	var bl := p.abilities.primary as DualBlades
	var t := dummy(p.global_position + Vector3(0, 0, -2.6))
	var side := dummy(p.global_position + Vector3(0, 0, 3.0))
	var far := dummy(p.global_position + Vector3(0.5, 0, -5.2))
	await physics(3)
	var hits: Array = []
	var rec := func(amount: float, who: Node3D, _e: bool, _c: bool) -> void:
		if who == t:
			hits.append(roundi(amount))
	p.dealt.connect(rec)
	for i in 100:
		if hits.size() < 3:
			bl.hold(1.0 / 60.0)
		await physics(1)
	p.dealt.disconnect(rec)
	check(hits.slice(0, 3) == [55, 65, 100], "combo deals 55, 65, 100 once each (got %s)" % str(hits))
	check(lost(side) == 0.0, "enemies behind are not hit")
	check(lost(far) == 0.0, "3.5 m reach is respected")
	side.queue_free()
	far.queue_free()
	t.queue_free()
	# Blade Rush
	bl.reset()
	await _stand(SPOT)
	check(not p.abilities.slots[0].try_activate(), "Blade Rush needs a target")
	t = dummy(ground(0, 88))
	await physics(3)
	await aim(t.center())
	check(p.abilities.slots[0].try_activate(), "Blade Rush locks an enemy 12 m away")
	await physics(40)
	check(lost(t) == 100.0 and p.global_position.distance_to(t.global_position) < 3.5, "Blade Rush closes in and deals 100")
	check(p.abilities.slots[0].data.cooldown == 8.0, "Blade Rush cooldown 8 s")
	t.queue_free()
	t = dummy(ground(0, 82))
	p.abilities.reset()
	await _stand(SPOT)
	await aim(t.center())
	check(not p.abilities.slots[0].try_activate(), "Blade Rush refuses targets beyond 15 m")
	# Deflect
	check(p.abilities.slots[1].try_activate(), "Deflect starts")
	await physics(4)
	var hp := p.health.health
	Effects.instance.projectile("enemy_bolt", t, 1, p.center() + Vector3(0, 0, -9), Vector3(0, 0, 1), {"damage": 30.0, "speed": 26.0, "radius": 0.14})
	await physics(75)
	check(p.health.health == hp, "deflected projectile does no damage to RAVEN")
	check(near(lost(t), 21.0, 0.1), "it returns with 70%% damage: 30 -> 21 (got %.1f)" % lost(t))
	await physics(85)
	check(not p.abilities.slots[1].active, "Deflect ends after 2.5 s")
	# from behind it must not work
	p.abilities.reset()
	p.abilities.slots[1].try_activate()
	Effects.instance.projectile("enemy_bolt", t, 1, p.center() + Vector3(0, 0, 6), Vector3(0, 0, -1), {"damage": 30.0, "speed": 26.0, "radius": 0.14})
	await physics(30)
	check(p.health.health == hp - 30.0, "shots from behind are not deflected")
	# Warrior Instinct
	p.abilities.reset()
	p.health.health = 300.0
	Combat.hit(p, 100.0, null, p.center())
	check(near(p.health.health, 200.0, 0.1), "no resistance above 30% health")
	Combat.hit(p, 100.0, null, p.center())
	check(near(p.health.health, 120.0, 0.1), "20% resistance below 30% health")
	p.health.restore()
	t.queue_free()
	# Phantom Blades
	var row: Array = []
	for i in 4:
		row.append(dummy(ground(0, 88 - i * 5)))
	await _stand(SPOT)
	await aim(row[2].center()) # flat line through the row; the road slopes here
	p.ultimate.add(100.0)
	p.abilities.slots[2].try_activate()
	check(near(p.effects.factor("attack_speed"), 1.35, 0.001) and near(p.effects.factor("speed"), 1.25, 0.001), "Phantom Blades: +35% attack speed, +25% speed")
	bl.hold(1.0 / 60.0)
	await physics(60)
	var got: Array = row.map(lost)
	check(got == [95.0, 95.0, 95.0, 0.0], "one energy blade: 95 damage, pierces up to 3 targets (got %s)" % str(got))
	for r: Node in row:
		r.queue_free()
	var left: float = p.abilities.slots[2].time_left
	await physics(int(left * 60) + 3)
	check(not p.abilities.slots[2].active and not p.effects.has("phantom_blades"), "Phantom Blades ends after 12 s")


func _robots() -> void:
	print("--- robots")
	await be("striker")
	var a := tr.spawn_enemy(Vector3(0, 0, 88), false)
	await physics(40)
	var d0 := a.global_position.distance_to(p.global_position)
	await physics(60)
	check(a.global_position.distance_to(p.global_position) < d0 - 2.0, "robot approaches the hero")
	var hp := p.health.health
	await ticks_until(func() -> bool: return p.health.health < hp, 400)
	check(near(hp - p.health.health, 40.0, 0.1), "robot strikes for 40")
	Combat.hit(a, 500.0, p, a.center())
	check(not a.health.is_alive(), "robot can be eliminated")
	await physics(310)
	check(a.health.is_alive() and a.health.health == 200.0, "robot respawns")
	tr.clear_enemies()
	p.health.restore()
	await _stand(SPOT)
	tr.spawn_enemy(Vector3(0, 0, 88), true)
	hp = p.health.health
	var n := await ticks_until(func() -> bool: return p.health.health < hp, 500)
	check(n < 500, "blaster robot hits with projectiles")
	tr.clear_enemies()
	check(tr.enemy_count() == 0, "clear enemies")


func _training() -> void:
	print("--- training ground")
	p.health.restore()
	for id: String in TrainingGround.HERO_PADS:
		await _stand(TrainingGround.HERO_PADS[id])
		await physics(24)
		check(p.hero.id == id, "station switches to " + id)
		check(p.visual.hero.id == id and p.health.max_health == HeroRegistry.hero(id).max_health, id + " body and health are right")
		await _stand(Vector3(0, 0, 30))
	p.health.take_damage(300.0)
	await _stand(TrainingGround.HEAL_PAD)
	await physics(150)
	check(p.health.health == p.health.max_health, "recovery station heals")
	await _stand(TrainingGround.ULT_PAD)
	await physics(190)
	check(p.ultimate.is_ready(), "ultimate station charges to 100%")
	await _stand(Vector3(0, 0, 30))
	tr.set_option("infinite_health", true)
	Combat.hit(p, 9999.0, null, p.center())
	check(p.health.health == p.health.max_health, "infinite health")
	tr.set_option("infinite_health", false)
	tr.switch_hero("nova")
	tr.set_option("infinite_ammo", true)
	var w := p.abilities.primary as MagazineWeapon
	for i in 200:
		w.hold(1.0 / 60.0)
		await physics(1)
	check(w.ammo == 10 and not w.is_recharging(), "infinite ammunition")
	tr.set_option("infinite_ammo", false)
	tr.set_option("no_cooldowns", true)
	p.abilities.slots[0].try_activate()
	await physics(2)
	check(p.abilities.slots[0].can_activate(), "no cooldowns")
	tr.set_option("no_cooldowns", false)
	tr.set_option("instant_ultimate", true)
	await physics(2)
	check(p.ultimate.is_ready(), "instant ultimate")
	tr.set_option("instant_ultimate", false)
	tr.switch_hero("striker")
	await _stand(Vector3(8.5, 0, 42))
	var full := tr.dps_target.health.health
	await aim(tr.dps_target.center())
	for i in 130:
		(p.abilities.primary as MagazineWeapon).hold(1.0 / 60.0)
		await physics(1)
	check(tr.dps > 90.0 and tr.dps < 220.0 and tr.dps_target.health.health == full, "DPS display works (%d DPS, total %d)" % [tr.dps, tr.dps_total])
	var extra := tr.get_children().filter(func(n: Node) -> bool: return n is TrainingTarget)
	var sh: TrainingTarget = extra.filter(func(x: TrainingTarget) -> bool: return x.shield > 0)[0]
	Combat.hit(sh, 100.0, p, sh.center())
	check(sh.health.shield == 50.0 and sh.health.health == 105.0, "shield target: shield takes damage first")
	var hd: TrainingTarget = extra.filter(func(x: TrainingTarget) -> bool: return x.head_only)[0]
	hd.is_head(hd.center())
	Combat.hit(hd, 50.0, p, hd.center())
	var body := hd.health.health
	hd.is_head(hd.head_position())
	Combat.hit(hd, 50.0, p, hd.head_position())
	check(body == 105.0 and hd.health.health == 55.0, "headshot target counts only headshots")
	tr.reset_session()
	await physics(5)
	check(tr.enemy_count() == 2 and ar.eliminations == 0 and not tr.options.values().has(true), "reset training session")
	tr.clear_enemies()


func _lifecycle() -> void:
	print("--- life cycle")
	var before := Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	for round_ in 2:
		for id: String in HeroRegistry.HEROES:
			p.equip(HeroRegistry.hero(id))
			p.ultimate.add(100.0)
			p.abilities.slots[2].try_activate()
			for i in 2:
				p.abilities.slots[i].try_activate()
			await physics(6)
	p.equip(HeroRegistry.hero("striker"))
	await physics(90)
	check(p.effects.active.is_empty() and get_tree().get_nodes_in_group("domes").is_empty() and Effects.instance.get_children().filter(func(n: Node) -> bool: return n is EnergyBarrier).is_empty(), "hero switching removes every running effect")
	var after := Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	check(after - before < 140, "no node leak after 8 switches (%d -> %d)" % [before, after])
	for id in ["striker", "nova", "raven", "hawk"]:
		p.equip(HeroRegistry.hero(id))
		p.ultimate.add(100.0)
		p.abilities.slots[2].try_activate()
		await physics(10)
		p.health.invulnerable = false
		p.health.take_damage(1e6)
		await physics(3)
		var clean := p.effects.active.is_empty() and p.abilities.all().all(func(a: Ability) -> bool: return not a.active) and not p.visual.shadow and not p.ultimate.frozen
		check(clean and not p.health.is_alive(), id + ": ultimate ends on elimination")
		await physics(200)
		check(p.health.is_alive() and p.health.health == p.hero.max_health and p.abilities.slots.all(func(a: Ability) -> bool: return a.cooldown_left == 0.0), id + ": respawns clean")


func _layout() -> void:
	print("--- HUD and layout editor")
	var ct: TouchControls = ar.hud.controls
	for id: String in HeroRegistry.HEROES:
		p.equip(HeroRegistry.hero(id))
		await wait(0.1)
		check(ct._by_id.ability_2.ability == p.abilities.slots[2] and ar.hud._portrait.texture == p.hero.portrait, "HUD follows " + id)
	p.ultimate.add(100.0)
	await tap(ct.button_position("ability_2"))
	check(p.abilities.slots[2].active, "touch ultimate button works")
	var before := ct.button_position("jump")
	var ed := LayoutEditor.new()
	ar.hud._root.add_child(ed)
	await wait(0.1)
	var at := ed.place("jump")
	touch(2, at, true)
	for i in 10:
		drag(2, at + Vector2(-6 * i, -9 * i), Vector2(-6, -9))
		await get_tree().process_frame
	touch(2, at, false)
	await wait(0.1)
	ed._size.value = 1.4
	var moved := ed.place("jump")
	check(moved.distance_to(at) > 60, "layout editor moves a button")
	await tap(ui("SaveLayout").get_global_rect().get_center())
	await wait(0.1)
	check(ct.button_position("jump").distance_to(moved) < 1.0 and ct.button_position("jump") != before and near(ct._by_id.jump.radius, 63.0, 0.1), "new place and size are used in the match")
	var saved := (Settings.values.layout as Dictionary).duplicate(true)
	Settings.values.layout = {}
	Settings.load_from_disk()
	check(Settings.values.layout == saved, "layout is saved on the device")
	Settings.set_value("layout", {})
	check(ct.button_position("jump") == before, "layout reset")


func _lobby_flow() -> void:
	print("--- hero menu")
	await _load("res://scenes/lobby.tscn")
	await wait(0.6)
	await tap(ui("Heroes").get_global_rect().get_center())
	await wait(0.5)
	for id in ["raven", "nova", "hawk"]:
		await tap(ui("Card_" + id).get_global_rect().get_center())
		await wait(0.3)
		check(scene().stage.visual.hero.id == id, "menu previews " + id)
	await tap(ui("SelectHero").get_global_rect().get_center())
	await wait(0.1)
	check(GameState.hero_id == "hawk", "Select Hero")
	GameState.hero_id = "striker"
	GameState.load_profile()
	check(GameState.hero_id == "hawk", "selected hero is saved and restored")
	await tap(ui("CloseHeroes").get_global_rect().get_center())
	await wait(0.4)
	check(scene().stage.visual.hero.id == "hawk", "lobby shows the selected hero")
	await tap(ui("Heroes").get_global_rect().get_center())
	await wait(0.5)
	await tap(ui("Card_raven").get_global_rect().get_center())
	await wait(0.3)
	await tap(ui("TryHero").get_global_rect().get_center())
	check(await wait_scene("VineArena"), "Try Hero opens the Training Ground")
	check(scene().player.hero.id == "raven", "match starts with the chosen hero")


## Minimal stand-in for a teammate until multiplayer exists.
class Ally:
	extends Node3D
	var team := 0
	var body_radius := 0.4
	var health := HealthComponent.new()

	func _ready() -> void:
		add_child(health)
		health.setup(100.0)
		add_to_group("combatants")

	func center() -> Vector3:
		return global_position + Vector3.UP
