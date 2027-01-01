class_name GameHud
extends CanvasLayer
## In-match HUD. The frame is shared; ammo, charge, combo, gauges and portrait follow the hero.

var player: Player
var training: TrainingGround
var controls := TouchControls.new()
var _root := Control.new()
var _safe := Control.new()
var _reticle := Reticle.new()
var _portrait: TextureRect
var _portrait_box: PanelContainer
var _hp_bar: ProgressBar
var _hp_label: Label
var _primary := PrimaryReadout.new()
var _gauges: VBoxContainer
var _gauge_rows: Array = []
var _chips: HBoxContainer
var _fps: Label
var _score: Label
var _acc: Label
var _dmg: Label
var _feed: VBoxContainer
var _toast: Label
var _toast_tw: Tween
var _call: Label
var _call_tw: Tween
var _vignette: ColorRect
var _tint: ColorRect
var _tint_tw: Tween
var _hurt := 0.0
var _pause: Control
var _dead: Control
var _dead_label: Label
var _dead_left := 0.0
var _shots0 := 0
var _total := 0
var _hits0 := 0
var _damage0 := 0
var _ult_was_ready := false
var match_hud: MatchHud ## null in training
var _practice_row: Control
var _status: Control
var _dead_by: Label


func setup(p: Player) -> void:
	player = p
	_root.theme = UIKit.theme()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.layout_direction = Control.LAYOUT_DIRECTION_LTR # thumbs do not swap sides with the language
	add_child(_root)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_tint = _edge(Color.BLACK)
	(_tint.material as ShaderMaterial).set_shader_parameter("strength", 0.85)
	_vignette = _edge(Color(0.85, 0.04, 0.02))
	_reticle.player = p
	_reticle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_reticle)
	_reticle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(controls)
	controls.setup(p)
	controls.pause_pressed.connect(set_paused.bind(true))
	controls.training_pressed.connect(open_training)
	_root.add_child(_safe)
	_safe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.fit_safe_area(_safe)
	_build_status()
	_build_score()
	_build_dead()
	reset_stats()
	p.health.damaged.connect(_on_damaged)
	p.dealt.connect(_on_dealt)
	p.hero_changed.connect(func(_h: HeroData) -> void: _bind_hero())
	p.effects.changed.connect(_refresh_chips)
	p.ability_used.connect(_on_ability)
	p.screen_tint.connect(_on_tint)
	p.notice.connect(func(t: String) -> void: call_out(t, UIKit.MUTED))
	p.ultimate.ready_to_use.connect(_on_ultimate_ready)
	p.respawned.connect(func() -> void:
		_dead.visible = false
		controls.enabled = true)
	Settings.changed.connect(_on_setting)
	_bind_hero()


## PLAY VS BOTS: the match screen joins, everything that belongs to practice leaves.
func start_match(g: MatchGame) -> void:
	_practice_row.visible = false
	controls.set_match(true)
	match_hud = MatchHud.new()
	_root.add_child(match_hud)
	_root.move_child(match_hud, _safe.get_index() + 1)
	match_hud.setup(self, g)
	controls.scores_pressed.connect(match_hud.toggle_board)
	controls.command_pressed.connect(match_hud.toggle_wheel)
	var dbg := AIDebug.new()
	_root.add_child(dbg)
	dbg.setup(g)


func end_match() -> void:
	_dead.visible = false
	controls.release_all()
	controls.enabled = false
	controls.visible = false
	_status.visible = false
	_reticle.visible = false


func toast(text: String) -> void:
	_toast.text = text
	_toast.add_theme_color_override("font_color", Combat.COLOR_ELIM.lightened(0.25))
	_toast_tw = _show(_toast, _toast_tw, 0.9)


func set_killer(who: String) -> void:
	_dead_by.text = Localization.f("by %s", who) if who != "" else ""


func _on_setting(k: String) -> void:
	if k == "show_fps":
		_fps.visible = Settings.get_value("show_fps")
	elif k == "language":
		_score.text = Localization.f("Eliminations %d", _total)
		_call.text = ""
		_toast.text = ""


func _edge(color: Color) -> ColorRect:
	var r := ColorRect.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = load("res://ui/damage_vignette.gdshader")
	m.set_shader_parameter("tint", color)
	r.material = m
	r.visible = false
	_root.add_child(r)
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return r


# ------------------------------------------------------------------ building blocks
func _build_status() -> void:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 12)
	_safe.add_child(row)
	_status = row
	row.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	row.grow_horizontal = Control.GROW_DIRECTION_BOTH
	row.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_portrait_box = PanelContainer.new()
	_portrait_box.custom_minimum_size = Vector2(78, 88)
	_portrait_box.size_flags_vertical = Control.SIZE_SHRINK_END
	_portrait_box.clip_contents = true
	_portrait_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_portrait_box)
	_portrait = TextureRect.new()
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait_box.add_child(_portrait)
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.alignment = BoxContainer.ALIGNMENT_END
	box.custom_minimum_size.x = 350
	box.add_theme_constant_override("separation", 5)
	row.add_child(box)
	_chips = HBoxContainer.new()
	_chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chips.add_theme_constant_override("separation", 6)
	box.add_child(_chips)
	_gauges = VBoxContainer.new()
	_gauges.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gauges.add_theme_constant_override("separation", 3)
	box.add_child(_gauges)
	_primary.player = player
	_primary.custom_minimum_size = Vector2(350, 30)
	_primary.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_primary)
	_hp_bar = UIKit.bar(UIKit.GREEN, 20)
	box.add_child(_hp_bar)
	_hp_label = UIKit.label("", 19, UIKit.WHITE, false, "bold")
	_hp_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hp_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_outline(_hp_label, 6)
	_hp_bar.add_child(_hp_label)


func _outline(l: Label, px := 7) -> void:
	l.add_theme_constant_override("outline_size", px)
	l.add_theme_color_override("font_outline_color", Color(0, 0.05, 0.03, 0.78))


func _banner(size: int, y: float) -> Label:
	var l := UIKit.label("", size, UIKit.WHITE, true)
	l.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	l.offset_left = -340
	l.offset_right = 340
	l.offset_top = y
	l.offset_bottom = y + size * 1.3
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_outline(l, 10)
	l.modulate.a = 0
	_root.add_child(l)
	return l


func _build_score() -> void:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 22)
	_safe.add_child(row)
	row.add_child(UIKit.label("VINE ARENA", 26, UIKit.WHITE, true))
	_score = UIKit.label("", 22, UIKit.GREEN, false, "bold")
	_dmg = UIKit.label("", 22, UIKit.WHITE)
	_acc = UIKit.label("", 22, UIKit.MUTED)
	_fps = UIKit.label("", 22, UIKit.GOLD, false, "bold")
	_fps.visible = Settings.get_value("show_fps")
	var both := HBoxContainer.new()
	both.mouse_filter = Control.MOUSE_FILTER_IGNORE
	both.add_theme_constant_override("separation", 22)
	_safe.remove_child(row)
	_safe.add_child(both)
	both.add_child(row)
	both.add_child(_fps)
	_practice_row = row
	for l: Label in [_score, _dmg, _acc]:
		row.add_child(l)
	for l: Label in row.get_children() + [_fps]:
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_outline(l)
	_feed = VBoxContainer.new()
	_feed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_feed.alignment = BoxContainer.ALIGNMENT_BEGIN
	_feed.position = Vector2(0, 44)
	_safe.add_child(_feed)
	_toast = _banner(34, -148)
	_call = _banner(30, -190)


func _build_dead() -> void:
	_dead = ColorRect.new()
	_dead.color = Color(0.10, 0.0, 0.0, 0.55)
	_dead.visible = false
	_root.add_child(_dead)
	_dead.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	v.grow_horizontal = Control.GROW_DIRECTION_BOTH
	v.grow_vertical = Control.GROW_DIRECTION_BOTH
	_dead.add_child(v)
	var t := UIKit.label("ELIMINATED", 84, UIKit.EMBER, true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	_dead_by = UIKit.label("", 30, UIKit.WHITE, false, "bold")
	_dead_by.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_dead_by)
	_dead_label = UIKit.label("", 28)
	_dead_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_dead_label)


## Everything that depends on which hero is played.
func _bind_hero() -> void:
	var h := player.hero
	_portrait.texture = h.portrait
	var s := UIKit.plate(h.accent.darkened(0.7), 0, 8, h.accent, 3)
	s.set_content_margin_all(3)
	_portrait_box.add_theme_stylebox_override("panel", s)
	for g: Array in _gauge_rows:
		(g[1] as Control).queue_free()
	_gauge_rows.clear()
	for a in player.abilities.all():
		_gauge_rows.append([a, _gauge_row()])
	_reticle.bind()
	_refresh_chips()


func _gauge_row() -> Control:
	var r := HBoxContainer.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_theme_constant_override("separation", 8)
	var l := UIKit.label("", 17, UIKit.WHITE, false, "bold")
	l.custom_minimum_size.x = 72
	_outline(l, 5)
	r.add_child(l)
	var b := UIKit.bar(UIKit.WHITE, 9)
	b.max_value = 1.0
	b.step = 0.0
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.add_child(b)
	var t := UIKit.label("", 17, UIKit.WHITE, false, "bold")
	t.custom_minimum_size.x = 84
	_outline(t, 5)
	r.add_child(t)
	r.visible = false
	_gauges.add_child(r)
	return r


# ------------------------------------------------------------------ feedback
func reset_stats() -> void:
	_shots0 = GameState.stats.shots
	_hits0 = GameState.stats.hits
	_damage0 = GameState.stats.damage
	_total = 0
	_score.text = Localization.f("Eliminations %d", 0)
	_acc.text = ""
	_dmg.text = Localization.f("Damage %d", 0)


func on_elimination(total: int, victim: String, xp: int) -> void:
	_total = total
	_score.text = Localization.f("Eliminations %d", total)
	_toast.text = Localization.f("%s eliminated  +%d XP", [Localization.t(victim), xp])
	_toast.add_theme_color_override("font_color", Combat.COLOR_ELIM.lightened(0.25))
	_toast_tw = _show(_toast, _toast_tw, 0.9)
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("separation", 8)
	var a := UIKit.label(player.hero.display_name, 20, player.hero.accent.lightened(0.3), false, "bold")
	var b := UIKit.label(victim, 20, UIKit.WHITE, false, "bold")
	_outline(a, 6)
	_outline(b, 6)
	line.add_child(a)
	line.add_child(UIKit.texture(player.hero.primary.icon, 22, Combat.COLOR_ELIM.lightened(0.3)))
	line.add_child(b)
	_feed.add_child(line)
	if _feed.get_child_count() > 4:
		_feed.get_child(0).queue_free()
	var tw := line.create_tween()
	tw.tween_interval(4.0)
	tw.tween_property(line, "modulate:a", 0.0, 0.5)
	tw.tween_callback(line.queue_free)


func _show(l: Label, old: Tween, hold: float) -> Tween:
	if old:
		old.kill()
	var tw := create_tween()
	l.modulate.a = 1.0
	l.pivot_offset = l.size * 0.5
	l.scale = Vector2.ONE * 1.25
	tw.tween_property(l, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_interval(hold)
	tw.tween_property(l, "modulate:a", 0.0, 0.35)
	return tw


## Short message above the crosshair (ability names, notices).
func call_out(text: String, color := UIKit.WHITE) -> void:
	_call.text = Localization.t(text)
	_call.add_theme_color_override("font_color", color)
	_call_tw = _show(_call, _call_tw, 0.6)


func _on_ability(a: Ability) -> void:
	if a != player.abilities.primary:
		call_out(Localization.t(a.data.display_name).to_upper(), player.hero.accent.lightened(0.35))
		Settings.vibrate(60 if a.data.is_ultimate else 25)
		if a.data.is_ultimate:
			_ult_was_ready = false


func _on_ultimate_ready() -> void:
	if not _ult_was_ready:
		_ult_was_ready = true
		Sfx.play("ult_ready", -5)
		Settings.vibrate(80)
		call_out("ULTIMATE READY", UIKit.GOLD)


func _on_dealt(_amount: float, _target: Node3D, elim: bool, crit: bool) -> void:
	_reticle.hit(elim, crit)
	Sfx.play("hit_marker", -3 if elim or crit else -8, 0.03)
	Settings.vibrate(20 if elim else 8)


func _on_damaged(_amount: float, from: Vector3) -> void:
	_reticle.damage_from(from)
	_hurt = 1.0


func _on_tint(color: Color, seconds: float) -> void:
	if _tint_tw:
		_tint_tw.kill()
	var m := _tint.material as ShaderMaterial
	_tint_tw = create_tween()
	if seconds > 0.0:
		m.set_shader_parameter("tint", color)
		_tint.visible = not Settings.get_value("reduced_effects")
		_tint_tw.tween_method(func(v: float) -> void: m.set_shader_parameter("amount", v), 0.0, 1.0, 0.35)
		_tint_tw.tween_interval(maxf(seconds - 0.8, 0.0))
	_tint_tw.tween_method(func(v: float) -> void: m.set_shader_parameter("amount", v), 1.0 if _tint.visible else 0.0, 0.0, 0.45)
	_tint_tw.tween_callback(func() -> void: _tint.visible = false)


func _refresh_chips() -> void:
	for c in _chips.get_children():
		c.queue_free()
	for e in player.effects.active:
		var t := UIKit.tag(e.name, e.color.lightened(0.3))
		t.set_meta("effect", e)
		var s := UIKit.plate(Color(0.01, 0.03, 0.025, 0.82), 0.16, 3, e.color, 2)
		s.set_content_margin_all(2)
		s.content_margin_left = 10
		s.content_margin_right = 10
		t.add_theme_stylebox_override("panel", s)
		_chips.add_child(t)


func show_eliminated(time: float) -> void:
	_dead_by.text = ""
	_dead_left = time
	_dead.visible = true
	controls.release_all()
	controls.enabled = false


func _process(delta: float) -> void:
	if player == null:
		return
	if _fps.visible:
		_fps.text = "%d FPS" % Engine.get_frames_per_second()
	var shots: int = GameState.stats.shots - _shots0
	if shots > 0 and not player.abilities.primary is DualBlades:
		_acc.text = Localization.f("Accuracy %d%%", mini(100, int(100.0 * (GameState.stats.hits - _hits0) / shots)))
	_dmg.text = Localization.f("Damage %d", GameState.stats.damage - _damage0)
	if _dead.visible:
		_dead_left = maxf(_dead_left - delta, 0.0)
		_dead_label.text = Localization.f("Back in %d", ceili(_dead_left))
	_update_health(delta)
	for g: Array in _gauge_rows:
		_update_gauge(g[0], g[1])
	for c in _chips.get_children():
		if c.has_meta("effect"):
			var e: StatusEffects.Effect = c.get_meta("effect")
			(c.get_child(0) as Label).text = "%s %d" % [Localization.t(e.name), ceili(e.left)]


func _update_health(delta: float) -> void:
	var h := player.health
	_hp_bar.max_value = h.max_health
	_hp_bar.value = h.health
	_hp_label.text = "%d / %d" % [ceili(h.health), int(h.max_health)] if not h.infinite else "Infinite health"
	var low := h.is_alive() and h.ratio() < 0.3
	(_hp_bar.get_theme_stylebox("fill") as StyleBoxFlat).bg_color = UIKit.EMBER if low else UIKit.GREEN_DIM.lightened(0.12)
	# damage flash on top of a slow heartbeat while health is low
	_hurt = maxf(_hurt - delta * 1.5, 0.0)
	var beat := (0.42 + 0.22 * sin(Time.get_ticks_msec() * 0.006)) if low else 0.0
	var a := maxf(_hurt, beat)
	_vignette.visible = a > 0.01
	if _vignette.visible:
		(_vignette.material as ShaderMaterial).set_shader_parameter("amount", a)


func _update_gauge(a: Ability, row: Control) -> void:
	var g := a.gauge()
	row.visible = not g.is_empty()
	if g.is_empty():
		return
	(row.get_child(0) as Label).text = g.label
	var b := row.get_child(1) as ProgressBar
	b.value = g.value
	(b.get_theme_stylebox("fill") as StyleBoxFlat).bg_color = g.color
	(row.get_child(2) as Label).text = g.text


func _notification(what: int) -> void:
	if player == null or not is_inside_tree():
		return
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		set_paused(not get_tree().paused)
	elif what == NOTIFICATION_APPLICATION_PAUSED and _pause == null:
		set_paused(true)


func set_paused(on: bool) -> void:
	if Router.busy or on == (_pause != null) or (match_hud and match_hud.game.phase == MatchGame.Phase.OVER):
		return
	get_tree().paused = on
	controls.release_all()
	if not on:
		_pause.queue_free()
		_pause = null
		GameState.save_profile()
		return
	var m := PauseMenu.new()
	m.in_match = match_hud != null
	m.resume.connect(set_paused.bind(false))
	m.respawn.connect(func() -> void:
		set_paused(false)
		if player.health.is_alive():
			player.respawn())
	m.leave.connect(func() -> void:
		GameState.match_config = null
		GameState.roster = []
		GameState.save_profile()
		Router.go(Router.LOBBY, "LOBBY", "Heading back"))
	_open(m)


func open_training() -> void:
	if training == null or _pause != null or Router.busy:
		return
	get_tree().paused = true
	controls.release_all()
	var m := TrainingMenu.new()
	m.layout_direction = Control.LAYOUT_DIRECTION_APPLICATION_LOCALE
	m.training = training
	m.closed.connect(set_paused.bind(false))
	_open(m)


func _open(m: Control) -> void:
	_pause = m
	m.process_mode = Node.PROCESS_MODE_ALWAYS
	_root.add_child(m)


class Reticle:
	extends Control
	## Crosshair per hero, hit marker, damage arcs, lock-on brackets.
	var player: Player
	var _aim: PerfectAim
	var _rush: BladeRush
	var _hit := 0.0
	var _elim := false
	var _crit := false
	var _spread := 0.0
	var _arcs: Array = []
	var _t := 0.0
	var _snap := 0.0
	var _last_lock := 0

	func bind() -> void:
		_aim = null
		_rush = null
		for a in player.abilities.slots:
			if a is PerfectAim:
				_aim = a
			elif a is BladeRush:
				_rush = a

	func hit(elim: bool, crit: bool) -> void:
		_hit = 1.0
		_elim = elim
		_crit = crit

	func damage_from(p: Vector3) -> void:
		_arcs.append([p, 1.0])

	func _process(delta: float) -> void:
		_t += delta
		_hit = maxf(_hit - delta * 4.0, 0.0)
		var want := clampf(player.velocity.length() / 9.0, 0, 1) * 9.0 + player.rig.arms.kick_amount() * 8.0
		_spread = lerpf(_spread, want, 1.0 - exp(-14.0 * delta))
		for a: Array in _arcs:
			a[1] -= delta * 0.9
		_arcs = _arcs.filter(func(a: Array) -> bool: return a[1] > 0.0)
		queue_redraw()

	func _draw() -> void:
		if not player.health.is_alive():
			return
		var c := size * 0.5
		match player.hero.weapon:
			"bow": _draw_bow(c)
			"blades": _draw_blades(c)
			_: _draw_cross(c)
		draw_circle(c, 2.6, Color(0, 0, 0, 0.5))
		draw_circle(c, 1.8, player.hero.accent.lightened(0.3))
		if _hit > 0.0:
			var col := Color(Combat.COLOR_ELIM if _elim else (Combat.COLOR_CRIT if _crit else UIKit.WHITE), _hit)
			var k := 13.0 + (1.0 - _hit) * 7.0
			var big := _elim or _crit
			for i in 4:
				var d := Vector2.RIGHT.rotated(PI / 4 + i * PI / 2)
				draw_line(c + d * k, c + d * (k + (17.0 if big else 12.0)), col, 4.0 if big else 3.2, true)
		for a: Array in _arcs:
			var to: Vector3 = a[0] - player.global_position
			var ang := atan2(to.x, -to.z) + player.rig.yaw - PI / 2
			draw_arc(c, 150, ang - 0.32, ang + 0.32, 20, Color(UIKit.EMBER, a[1]), 11.0, true)
		if _aim and _aim.active:
			_draw_locks()
		elif _rush and _rush.can_activate():
			var e := _rush.find_target()
			if e:
				_bracket(e, 17.0, Color(player.hero.accent, 0.8), false)

	func _draw_cross(c: Vector2) -> void:
		var g := 8.0 + _spread
		for i in 4:
			var d := Vector2.RIGHT.rotated(i * PI / 2)
			draw_line(c + d * (g - 1), c + d * (g + 11), Color(0, 0, 0, 0.55), 5.0)
			draw_line(c + d * g, c + d * (g + 10), UIKit.WHITE, 2.6)

	func _draw_bow(c: Vector2) -> void:
		var b := player.abilities.primary as EnergyBow
		var g := lerpf(26.0 + _spread, 11.0, b.charge)
		for s in [-1.0, 1.0]:
			draw_arc(c, g + 8, PI / 2 - 0.6 + (PI if s < 0 else 0.0), PI / 2 + 0.6 + (PI if s < 0 else 0.0), 14, Color(0, 0, 0, 0.5), 5.0, true)
			draw_arc(c, g + 8, PI / 2 - 0.6 + (PI if s < 0 else 0.0), PI / 2 + 0.6 + (PI if s < 0 else 0.0), 14, UIKit.WHITE, 2.6, true)
		if b.drawing:
			draw_arc(c, 42, -PI / 2, -PI / 2 + TAU, 48, Color(0, 0, 0, 0.35), 6.0, true)
			draw_arc(c, 42, -PI / 2, -PI / 2 + TAU * b.charge, 48, UIKit.WHITE if b.charge >= 1.0 else player.hero.accent, 5.0, true)

	func _draw_blades(c: Vector2) -> void:
		var g := 12.0 + _spread * 0.6
		for s in [-1.0, 1.0]:
			var p := c + Vector2(s * g, 0)
			for w: Array in [[Color(0, 0, 0, 0.5), 6.0], [UIKit.WHITE, 2.8]]:
				draw_polyline([p + Vector2(s * 9, -10), p, p + Vector2(s * 9, 10)], w[0], w[1], true)

	func _bracket(e: Node3D, half: float, col: Color, spin: bool) -> void:
		var cam := player.rig.camera
		var p: Vector3 = e.center()
		if cam.is_position_behind(p):
			return
		var s := cam.unproject_position(p) * (size / Vector2(get_viewport().get_visible_rect().size))
		var a := _t * 1.4 if spin else 0.0
		for i in 4:
			var d := Vector2(1, 1).rotated(i * PI / 2 + a)
			var x := s + d * half
			draw_polyline([x - Vector2(d.x, 0).rotated(0) * half * 0.5, x, x - Vector2(0, d.y) * half * 0.5], col, 3.0, true)

	## Perfect Aim targeting: a turning ring round the screen centre, small marks on every candidate,
	## and a four-part bracket that snaps shut on the current target.
	func _draw_locks() -> void:
		var green := Color(0.3, 1.0, 0.5)
		var c := size * 0.5
		for i in 3:
			var a := _t * 0.7 + i * TAU / 3.0
			draw_arc(c, 118, a, a + 0.9, 20, Color(green, 0.55), 2.5, true)
			draw_arc(c, 128, -a * 1.4, -a * 1.4 + 0.35, 10, Color(green, 0.85), 4.0, true)
		if not Settings.get_value("reduced_effects"):
			var s := fmod(_t * 0.6, 1.0)
			draw_arc(c, 60 + s * 240.0, 0, TAU, 64, Color(green, (1.0 - s) * 0.28), 2.0, true)
		var cam := player.rig.camera
		for e in _aim.candidates():
			if e != _aim.target:
				_bracket(e, 14.0, Color(green, 0.55), false)
		if e_changed():
			_snap = 1.0
		_snap = move_toward(_snap, 0.0, get_process_delta_time() * 4.5)
		if is_instance_valid(_aim.target) and not cam.is_position_behind(_aim.target.center()):
			var half := 27.0 + 46.0 * _snap * _snap
			_bracket(_aim.target, half, green, false)
			var p := cam.unproject_position(_aim.target.center()) * (size / Vector2(get_viewport().get_visible_rect().size))
			draw_arc(p, half + 9.0, _t * 2.2, _t * 2.2 + 1.5, 16, Color(green, 0.8), 3.0, true)
			draw_arc(p, half + 9.0, _t * 2.2 + PI, _t * 2.2 + PI + 1.5, 16, Color(green, 0.8), 3.0, true)
			var hp := clampf(_aim.target.health.ratio(), 0.0, 1.0) if "health" in _aim.target and _aim.target.health else 1.0
			draw_rect(Rect2(p + Vector2(-26, half + 16), Vector2(52, 5)), Color(0, 0, 0, 0.6))
			draw_rect(Rect2(p + Vector2(-26, half + 16), Vector2(52 * hp, 5)), green)
			var m := roundi(_aim.target.global_position.distance_to(player.global_position))
			draw_string_outline(UIKit.font("bold"), p + Vector2(half + 14, 6), "%d m" % m, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 6, Color(0, 0.05, 0.02, 0.8))
			draw_string(UIKit.font("bold"), p + Vector2(half + 14, 6), "%d m" % m, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, green.lightened(0.4))
			var lead := _aim.aim_solution()
			if not cam.is_position_behind(lead):
				draw_arc(cam.unproject_position(lead), 7, 0, TAU, 20, Color(0.75, 1, 0.8), 2.5, true)

	func e_changed() -> bool:
		var now: Variant = _aim.target if is_instance_valid(_aim.target) else null
		var id := (now as Node).get_instance_id() if now else 0
		var yes := id != _last_lock
		_last_lock = id
		return yes


class PrimaryReadout:
	extends Control
	## Orbs, energy cells, bow charge or combo – whatever the hero's primary needs.
	var player: Player

	func _process(_d: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var p := player.abilities.primary
		if p is MagazineWeapon:
			_magazine(p)
		elif p is EnergyBow:
			_bow(p)
		elif p is DualBlades:
			_combo(p)

	func _num(t: String, col: Color) -> void:
		var f := UIKit.font("black")
		draw_string_outline(f, Vector2(0, 26), t, HORIZONTAL_ALIGNMENT_RIGHT, 46, 32, 8, Color(0, 0.04, 0.03, 0.8))
		draw_string(f, Vector2(0, 26), t, HORIZONTAL_ALIGNMENT_RIGHT, 46, 32, col)

	func _magazine(f: MagazineWeapon) -> void:
		var free := f.unlimited()
		var charging := f.is_recharging()
		_num("∞" if free else str(f.ammo), UIKit.EMBER if f.ammo <= 2 and not free else UIKit.WHITE)
		var x0 := 60.0
		var step := (size.x - x0) / f.max_ammo
		var fill := float(f.ammo)
		if free:
			fill = f.max_ammo
		elif charging:
			fill = (1.0 - f.recharge_left / f.recharge_time) * f.max_ammo
		var col := UIKit.GREEN_DIM if charging else player.hero.accent
		for i in f.max_ammo:
			var c := Vector2(x0 + step * (i + 0.5), size.y * 0.5)
			var k := clampf(fill - i, 0, 1)
			if player.hero.weapon == "orbs":
				draw_circle(c, 9.5, Color(0.02, 0.04, 0.03, 0.7))
				if k > 0.0:
					draw_circle(c, 8.5 * k, col)
					if not charging:
						draw_circle(c + Vector2(-1.2, -1.2), 3.6, Color("ffe9df"))
			else:
				var w := step * 0.62
				draw_rect(Rect2(c - Vector2(w * 0.5, 11), Vector2(w, 22)), Color(0.02, 0.04, 0.03, 0.7))
				if k > 0.0:
					draw_rect(Rect2(c + Vector2(-w * 0.5 + 2, 9 - 18 * k), Vector2(w - 4, 18 * k)), col)

	func _bow(b: EnergyBow) -> void:
		_num("∞", UIKit.WHITE)
		var r := Rect2(62, 9, size.x - 62, 13)
		draw_rect(r, Color(0.02, 0.04, 0.03, 0.7))
		draw_rect(Rect2(r.position + Vector2(2, 2), Vector2((r.size.x - 4) * b.charge, r.size.y - 4)), UIKit.WHITE if b.charge >= 1.0 else player.hero.accent)

	func _combo(d: DualBlades) -> void:
		var lit := d.combo if d.combo > 0 else (3 if d.swinging() else 0)
		var vals: Array = d.param("damages", [55.0, 65.0, 100.0])
		var f := UIKit.font("bold")
		for i in 3:
			var w := (size.x - 12.0) / 3.0
			var r := Rect2(i * (w + 6), 3, w, 24)
			draw_rect(r, Color(player.hero.accent.darkened(0.1), 0.9) if i < lit else Color(0.02, 0.04, 0.03, 0.7))
			draw_rect(r, Color(player.hero.accent.lightened(0.3), 0.8), false, 1.5)
			draw_string(f, r.position + Vector2(0, 19), Localization.f("Hit %d – %d", [i + 1, vals[i]]), HORIZONTAL_ALIGNMENT_CENTER, w, 18, UIKit.WHITE)


class PauseMenu:
	extends ColorRect
	signal resume
	signal respawn
	signal leave
	var in_match := false

	func _ready() -> void:
		color = Color(0.028, 0.034, 0.048, 0.80)
		layout_direction = Control.LAYOUT_DIRECTION_APPLICATION_LOCALE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var v := VBoxContainer.new()
		v.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		v.offset_left = -180
		v.offset_right = 180
		v.grow_vertical = Control.GROW_DIRECTION_BOTH
		v.add_theme_constant_override("separation", 14)
		add_child(v)
		var t := UIKit.label("PAUSED", 64, UIKit.WHITE, true)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(t)
		for b: Array in [["Resume", "play", true, resume], ["Settings", "settings", false, null], ["Respawn", "recharge", false, respawn], ["Return to lobby", "home", false, leave]]:
			if in_match and b[0] == "Respawn":
				continue # no free teleport in a match
			var btn := UIKit.button(b[0], b[1], b[2], 28, Vector2(360, 66))
			btn.name = String(b[0]).to_pascal_case()
			v.add_child(btn)
			if b[3] == null:
				btn.pressed.connect(func() -> void:
					var sp := SettingsPanel.new()
					v.visible = false
					color.a = 0.0
					sp.closed.connect(func() -> void:
						v.visible = true
						color.a = 0.80)
					add_child(sp))
			else:
				btn.pressed.connect((b[3] as Signal).emit)
