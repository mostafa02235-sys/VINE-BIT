class_name MatchHud
extends Control
## What a match adds to GameHud: score and clock, line-ups, kill feed, countdown, team messages and
## markers, command wheel, scoreboard, results. Reads MatchGame, never changes the rules.

const COOLDOWN := 1.4 ## between two commands
const MARK_TIME := 7.0

var game: MatchGame
var hud: GameHud
var wheel := CommandWheel.new()
var board: Control
var results: MatchResults
var _clock: Label
var _goal: Label
var _own: Label
var _rival: Label
var _faces := {} ## hero -> Control
var _allies := {} ## hero -> [row, bar]
var _feed := VBoxContainer.new()
var _chat := VBoxContainer.new()
var _big: Label
var _big_tw: Tween
var _shield: PanelContainer
var _marks := Markers.new()
var _ready_in := 0.0
var _warned := {}
var _killer := ""


func setup(h: GameHud, g: MatchGame) -> void:
	hud = h
	game = g
	name = "MatchHud"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	_marks.hud = self
	add_child(_marks)
	_marks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var safe := Control.new()
	safe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(safe)
	UIKit.fit_safe_area(safe)
	_build_top(safe)
	_build_left(safe)
	_feed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_feed.add_theme_constant_override("separation", 3)
	safe.add_child(_feed)
	_feed.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_feed.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_feed.offset_top = 76
	_big = UIKit.label("", 120, UIKit.WHITE, true)
	MatchUi.outline(_big, 16)
	_big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_big.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_big)
	_big.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_big.offset_bottom = -200
	_big.modulate.a = 0.0
	_shield = UIKit.tag("PROTECTED", UIKit.GREEN.lightened(0.3))
	add_child(_shield)
	_shield.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_shield.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_shield.offset_top = -200
	_shield.offset_bottom = -172
	_shield.visible = false
	add_child(wheel)
	wheel.chosen.connect(command)
	game.countdown.connect(_on_countdown)
	game.started.connect(func() -> void:
		_shout("FIGHT!", UIKit.GREEN, 0.7)
		Sfx.play("ult_ready", -6))
	game.eliminated.connect(_on_eliminated)
	game.score_changed.connect(_refresh_score)
	game.replied.connect(func(h2: Player, text: String) -> void: _say(h2.display_name, text, game.color_of(h2.team)))
	game.ended.connect(_on_ended)
	game.player.health.died.connect(_on_player_died)
	_refresh_score()
	_shout("GET READY", UIKit.WHITE, 2.0)


# ------------------------------------------------------------------ layout
func _build_top(p: Control) -> void:
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 0)
	p.add_child(v)
	v.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	v.grow_horizontal = Control.GROW_DIRECTION_BOTH
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)
	var mine := _faces_row(game.heroes.filter(func(h: Player) -> bool: return h.team == 0))
	row.add_child(mine)
	_own = _score_box(row, game.color_of(0))
	var mid := PanelContainer.new()
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid.add_theme_stylebox_override("panel", UIKit.plate(Color(0.03, 0.04, 0.055, 0.82), 0, 6))
	row.add_child(mid)
	_clock = UIKit.label("", 32, UIKit.WHITE, true)
	_clock.custom_minimum_size.x = 72
	_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mid.add_child(_clock)
	_rival = _score_box(row, MatchRoster.ENEMY)
	if not game.is_ffa():
		row.add_child(_faces_row(game.heroes.filter(func(h: Player) -> bool: return h.team != 0)))
	_goal = UIKit.label(Localization.f("First to %d", game.config.limit), 17, UIKit.WHITE, false, "bold")
	MatchUi.outline(_goal, 6)
	_goal.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_goal)


func _score_box(row: Control, c: Color) -> Label:
	var b := PanelContainer.new()
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_theme_stylebox_override("panel", UIKit.plate(Color(c.darkened(0.35), 0.9), 0, 6))
	row.add_child(b)
	var l := UIKit.label("0", 32, UIKit.WHITE, true)
	l.custom_minimum_size.x = 40
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.add_child(l)
	return l


func _faces_row(list: Array) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_theme_constant_override("separation", 3)
	var px := 36.0 if list.size() <= 5 else 28.0
	if game.is_ffa():
		return r
	for h: Player in list:
		var f := MatchUi.portrait(h.hero.id, px, game.color_of(h.team))
		_faces[h] = f
		r.add_child(f)
	return r


func _build_left(p: Control) -> void:
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 4)
	p.add_child(v)
	v.position = Vector2(0, 38 if Settings.get_value("show_fps") else 4)
	for h in game.heroes:
		if h == game.player or h.team != 0 or game.is_ffa():
			continue
		var r := HBoxContainer.new()
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.add_theme_constant_override("separation", 8)
		v.add_child(r)
		var e := game.stats.of(h)
		r.add_child(MatchUi.portrait(h.hero.id, 34, game.color_of(0)))
		var c := VBoxContainer.new()
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_theme_constant_override("separation", 0)
		r.add_child(c)
		var n := MatchUi.name_tag(e.name, true, 18)
		MatchUi.outline(n.get_child(0), 6)
		c.add_child(n)
		var b := UIKit.bar(game.color_of(0), 7)
		b.custom_minimum_size.x = 128
		b.max_value = 1.0
		b.step = 0.0
		c.add_child(b)
		_allies[h] = [r, b]
	_chat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chat.add_theme_constant_override("separation", 2)
	v.add_child(_chat)


# ------------------------------------------------------------------ live values
func _process(delta: float) -> void:
	_ready_in = maxf(_ready_in - delta, 0.0)
	_clock.text = MatchUi.clock(game.time_left)
	_clock.add_theme_color_override("font_color", UIKit.EMBER if game.time_left <= 30.0 else UIKit.WHITE)
	for h: Player in _faces:
		(_faces[h] as Control).modulate = Color.WHITE if h.health.is_alive() else Color(0.35, 0.35, 0.38, 0.75)
	for h: Player in _allies:
		(_allies[h][1] as ProgressBar).value = h.health.ratio() if h.health.is_alive() else 0.0
		(_allies[h][0] as Control).modulate.a = 1.0 if h.health.is_alive() else 0.45
	_shield.visible = game.is_protected(game.player) and results == null
	if game.phase == MatchGame.Phase.ACTIVE:
		for t: int in [60, 30, 10]:
			if game.time_left <= t and not _warned.has(t) and game.config.minutes * 60.0 > t:
				_warned[t] = true
				hud.call_out(Localization.f("%d seconds left", t), UIKit.GOLD)


func _refresh_score() -> void:
	_own.text = str(game.scores.get(0, 0))
	_rival.text = str(game.rival_score(0))


func _shout(text: String, color: Color, hold: float) -> void:
	_big.text = text
	_big.add_theme_color_override("font_color", color)
	if _big_tw:
		_big_tw.kill()
	_big_tw = create_tween()
	_big.modulate.a = 1.0
	_big.pivot_offset = _big.size * 0.5
	_big.scale = Vector2.ONE * 1.35
	_big_tw.tween_property(_big, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_big_tw.tween_interval(hold)
	_big_tw.tween_property(_big, "modulate:a", 0.0, 0.25)


func _on_countdown(n: int) -> void:
	if n >= 1:
		_shout(str(n), UIKit.WHITE, 0.6)
		Sfx.play("ui_tap", -2)


func _on_eliminated(k: MatchStats.Entry, v: MatchStats.Entry, helpers: Array) -> void:
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.alignment = BoxContainer.ALIGNMENT_END
	line.add_theme_constant_override("separation", 7)
	var me := game.stats.of(game.player)
	if k:
		line.add_child(_feed_name(k, k == me))
	line.add_child(UIKit.texture(HeroRegistry.hero(k.hero_id).primary.icon if k else UIKit.icon("close"), 20, Combat.COLOR_ELIM.lightened(0.3)))
	line.add_child(_feed_name(v, v == me))
	_feed.add_child(line)
	if _feed.get_child_count() > 5:
		_feed.get_child(0).queue_free()
	_fade(line, 5.0)
	if k == me and v != me:
		hud.toast(Localization.f("%s eliminated", v.name))
	elif helpers.has(me):
		hud.toast(Localization.f("Assist: %s", v.name))
	if v == me:
		_killer = k.name if k and k != me else ""


func _feed_name(e: MatchStats.Entry, bold: bool) -> Label:
	var l := UIKit.label(e.name, 20 if bold else 19, UIKit.WHITE if bold else game.color_of(e.team).lightened(0.25), false, "bold")
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	return MatchUi.outline(l, 6)


func _fade(c: Control, hold: float) -> void:
	var tw := c.create_tween()
	tw.tween_interval(hold)
	tw.tween_property(c, "modulate:a", 0.0, 0.5)
	tw.tween_callback(c.queue_free)


func _on_player_died() -> void:
	wheel.close()
	if game.phase != MatchGame.Phase.ACTIVE:
		return
	# the killer is credited within this frame
	hud.show_eliminated(game.config.respawn_time)
	await get_tree().process_frame
	await get_tree().process_frame
	hud.set_killer(_killer)


# ------------------------------------------------------------------ team commands
func toggle_wheel() -> void:
	if wheel.visible:
		wheel.close()
	elif game.phase == MatchGame.Phase.ACTIVE and game.player.health.is_alive():
		wheel.open()


## Sends one command. Returns how many bots answer the call.
func command(kind: String) -> int:
	if game.phase != MatchGame.Phase.ACTIVE or not game.player.health.is_alive():
		return 0
	if _ready_in > 0.0:
		hud.call_out("Wait a moment", UIKit.MUTED)
		return 0
	if kind == "ultimate" and not game.player.ultimate.is_ready():
		hud.call_out("Ultimate not ready", UIKit.MUTED)
		return 0
	_ready_in = COOLDOWN
	var me := game.player
	var at := me.global_position
	if kind in ["attack", "enemy", "ping"]:
		at = aimed_point()
	if kind in ["attack", "enemy", "ping", "defend"]:
		_marks.add(at, kind)
	_say(me.display_name, CommandWheel.text_of(kind), UIKit.WHITE)
	Sfx.play("ui_tap", -2)
	return game.director.team(me.team).command(kind, at)


## Ground or wall under the crosshair.
func aimed_point() -> Vector3:
	var cam := game.player.rig.camera
	var from := cam.global_position
	var to := from - cam.global_basis.z * 160.0
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	var hit := game.get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position if hit else game.player.global_position - cam.global_basis.z * 30.0


func _say(who: String, text: String, color: Color) -> void:
	var r := HBoxContainer.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_theme_constant_override("separation", 6)
	var a := UIKit.label(who + ":", 18, color.lightened(0.2), false, "bold")
	a.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	r.add_child(MatchUi.outline(a, 6))
	r.add_child(MatchUi.outline(UIKit.label(text, 18), 6))
	_chat.add_child(r)
	if _chat.get_child_count() > 4:
		_chat.get_child(0).queue_free()
	_fade(r, 4.5)


# ------------------------------------------------------------------ scoreboard and end
func toggle_board() -> void:
	if board:
		board.queue_free()
		board = null
		return
	if results:
		return
	var p := PanelContainer.new()
	p.name = "LiveBoard"
	p.z_index = 20
	p.add_theme_stylebox_override("panel", UIKit.plate(Color(0.02, 0.028, 0.04, 0.93), 0, 10, Color(1, 1, 1, 0.12), 2))
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	p.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			toggle_board())
	add_child(p)
	var s := Scoreboard.new()
	s.custom_minimum_size.x = 1180
	p.add_child(s)
	s.setup(game)
	p.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BOTH
	board = p


func _on_ended(_r: Dictionary) -> void:
	wheel.close()
	if board:
		toggle_board()
	hud.end_match()
	_shout("TIME UP" if game.time_left <= 0.0 else "MATCH OVER", UIKit.WHITE, 1.3)
	await get_tree().create_timer(1.9).timeout
	if not is_inside_tree():
		return
	results = MatchResults.new()
	results.setup(game)
	results.z_index = 20
	results.leave.connect(leave)
	results.again.connect(again)
	add_child(results)


func leave() -> void:
	GameState.match_config = null
	GameState.roster = []
	GameState.save_profile()
	Router.go(Router.LOBBY, "LOBBY", "Heading back")


## Same options, new line-up, possibly an adapted level.
func again() -> void:
	if results and results.has_meta("used"):
		return
	results.set_meta("used", true)
	TeamIntro.open(self, game.config)


class Markers:
	extends Control
	## Places marked by the player's commands, kept at the screen edge when out of view.
	var hud: MatchHud
	var list: Array = []

	func add(at: Vector3, kind: String) -> void:
		list.append([at, MARK_TIME, kind])
		if list.size() > 3:
			list.pop_front()

	func _process(delta: float) -> void:
		if list.is_empty():
			return
		for m: Array in list:
			m[1] -= delta
		list = list.filter(func(m: Array) -> bool: return m[1] > 0.0)
		queue_redraw()

	func _draw() -> void:
		var cam := get_viewport().get_camera_3d()
		if cam == null:
			return
		for m: Array in list:
			var p: Vector3 = m[0] + Vector3.UP * 0.6
			var s := cam.unproject_position(p)
			if cam.is_position_behind(p):
				s = Vector2(size.x - s.x, size.y)
			s = s.clamp(Vector2(60, 110), size - Vector2(60, 130))
			var a := clampf(float(m[1]), 0.0, 1.0)
			var c: Color = {"enemy": UIKit.EMBER, "attack": UIKit.EMBER, "defend": Color("4fb4ff")}.get(m[2], UIKit.GOLD)
			var r := 19.0 + 9.0 * maxf(0.0, float(m[1]) - MARK_TIME + 0.4) / 0.4
			draw_colored_polygon(PackedVector2Array([s + Vector2(0, -r), s + Vector2(r, 0), s + Vector2(0, r), s + Vector2(-r, 0)]), Color(0.02, 0.03, 0.04, 0.75 * a))
			draw_polyline(PackedVector2Array([s + Vector2(0, -r), s + Vector2(r, 0), s + Vector2(0, r), s + Vector2(-r, 0), s + Vector2(0, -r)]), Color(c, a), 3.0, true)
			draw_texture_rect(UIKit.icon({"defend": "shield", "attack": "attack"}.get(m[2], "target")), Rect2(s - Vector2(10, 10), Vector2(20, 20)), false, Color(c.lightened(0.3), a))
			draw_string_outline(UIKit.font("bold"), s + Vector2(-30, r + 18), "%d m" % roundi(hud.game.player.global_position.distance_to(m[0])), HORIZONTAL_ALIGNMENT_CENTER, 60, 17, 5, Color(0, 0.03, 0.03, a))
			draw_string(UIKit.font("bold"), s + Vector2(-30, r + 18), "%d m" % roundi(hud.game.player.global_position.distance_to(m[0])), HORIZONTAL_ALIGNMENT_CENTER, 60, 17, Color(1, 1, 1, a))
