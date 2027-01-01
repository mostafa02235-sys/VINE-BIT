extends Node3D
## Main lobby: 3D stage plus menu UI.

const PANELS := ["Heroes", "Modes", "Missions", "Inventory"]

var stage := LobbyStage.new()
var _layer := CanvasLayer.new()
var _root := Control.new()
var _ui := Control.new()
var _touch := Control.new()
var _xp: ProgressBar
var _name: Label
var _level: Label
var _bits: Label
var _mode_label: Label
var _notice_dot: Control
var _inspect_bar: Control
var _hero_tag: HBoxContainer
var _avatar: TextureRect
var _news_title: Label
var _news_text: Label
var _heroes: HeroMenu
var _overlay: Control
var _setup: MatchSetup
var _gestures: LobbyStage.Gestures
var _shown_xp := -1
var _built := false


func is_built() -> bool:
	return _built


func _ready() -> void:
	Sfx.pad(true)
	add_child(stage)
	add_child(_layer)
	_root.theme = UIKit.theme()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(_root)
	var shade := TextureRect.new() # darkens the edges so labels stay readable over the city
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.30, 0.70, 1.0])
	g.colors = PackedColorArray([Color(0.01, 0.03, 0.03, 0.72), Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0.01, 0.03, 0.03, 0.72)])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	shade.texture = gt
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_touch.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_gestures = LobbyStage.Gestures.new(stage)
	_touch.gui_input.connect(_gestures.handle)
	_root.add_child(_touch)
	_root.add_child(_ui)
	_ui.add_child(shade)
	var safe := Control.new()
	safe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(safe)
	UIKit.fit_safe_area(safe)
	_build_profile(safe)
	_build_top_right(safe)
	_build_left(safe)
	_build_right(safe)
	_build_play(safe)
	_build_hero_tag(safe)
	_build_inspect_bar()
	GameState.profile_changed.connect(_refresh)
	Settings.changed.connect(func(k: String) -> void:
		if k == "language":
			_refresh())
	_refresh()
	_built = true


func _exit_tree() -> void:
	Sfx.pad(false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_inside_tree():
		if _setup:
			_setup.back()
		elif _heroes:
			_heroes.close()
		elif _overlay:
			_close_overlay()
		elif stage.inspecting:
			_set_inspect(false)
		else:
			GameState.save_profile()
			get_tree().quit()


# ------------------------------------------------------------ layout blocks
func _build_profile(p: Control) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	p.add_child(row)
	var av := Panel.new()
	av.custom_minimum_size = Vector2(74, 74)
	av.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	av.add_theme_stylebox_override("panel", UIKit.plate(UIKit.CHARCOAL, 0, 10, UIKit.GREEN, 3))
	row.add_child(av)
	var pic := TextureRect.new()
	_avatar = pic
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 3)
	av.add_child(pic)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(v)
	_name = UIKit.label("", 30, UIKit.WHITE, false, "bold")
	v.add_child(_name)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	v.add_child(h)
	_level = UIKit.label("", 20, UIKit.GREEN, false, "bold")
	h.add_child(_level)
	_xp = UIKit.bar(UIKit.GREEN, 10)
	_xp.custom_minimum_size.x = 150
	_xp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(_xp)
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for s in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(s, StyleBoxEmpty.new())
	b.pressed.connect(_open_profile)
	av.add_child(b)
	UIKit.pop_in(row, Vector2(-40, 0), 0.05)


func _build_top_right(p: Control) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	row.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	p.add_child(row)
	var cur := PanelContainer.new()
	cur.add_theme_stylebox_override("panel", UIKit.panel(Color.TRANSPARENT, Color(1, 1, 1, 0.12), 12, Vector2(18, 8)))
	row.add_child(cur)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	cur.add_child(h)
	h.add_child(UIKit.texture(UIKit.icon("bits"), 32, UIKit.GREEN))
	_bits = UIKit.label("0", 26, UIKit.WHITE, false, "bold")
	h.add_child(_bits)
	var bell := UIKit.button("", "bell", false, 24, Vector2(66, 58))
	bell.pressed.connect(_open_notifications)
	row.add_child(bell)
	_notice_dot = ColorRect.new()
	_notice_dot.color = UIKit.EMBER
	_notice_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bell.add_child(_notice_dot)
	_notice_dot.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_notice_dot.offset_left = -19
	_notice_dot.offset_right = -7
	_notice_dot.offset_top = 6
	_notice_dot.offset_bottom = 18
	var set_b := UIKit.button("", "settings", false, 26, Vector2(66, 58))
	set_b.name = "SettingsButton"
	set_b.pressed.connect(_open_settings)
	row.add_child(set_b)


func _build_left(p: Control) -> void:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	v.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	v.grow_vertical = Control.GROW_DIRECTION_BOTH
	v.offset_top += 34
	p.add_child(v)
	for i in PANELS.size():
		var n: String = PANELS[i]
		var b := UIKit.button(n, n.to_lower(), false, 28, Vector2(236, 66))
		b.name = n
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(Callable(self, "_open_" + n.to_lower()))
		v.add_child(b)
		UIKit.pop_in(b, Vector2.ZERO, 0.08 + 0.05 * i)


func _build_right(p: Control) -> void:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	v.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	v.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	v.offset_top = 86
	p.add_child(v)
	var card := PanelContainer.new()
	card.custom_minimum_size.x = 318
	card.add_theme_stylebox_override("panel", UIKit.panel(UIKit.PURPLE))
	v.add_child(card)
	var c := VBoxContainer.new()
	c.add_theme_constant_override("separation", 4)
	card.add_child(c)
	_news_title = UIKit.label("", 25, UIKit.WHITE, true)
	c.add_child(_news_title)
	_news_text = _wrap("")
	c.add_child(_news_text)
	var up := UIKit.button("Game updates", "news", false, 23, Vector2(318, 56))
	up.alignment = HORIZONTAL_ALIGNMENT_LEFT
	up.pressed.connect(_open_updates)
	v.add_child(up)
	var fr := UIKit.button("Friends", "friends", false, 23, Vector2(318, 56))
	fr.alignment = HORIZONTAL_ALIGNMENT_LEFT
	fr.pressed.connect(_open_friends)
	v.add_child(fr)
	UIKit.pop_in(v, Vector2(40, 0), 0.12)


func _build_play(p: Control) -> void:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	v.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	v.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	v.grow_vertical = Control.GROW_DIRECTION_BEGIN
	p.add_child(v)
	var tr := UIKit.button("Training Ground", "target", false, 24, Vector2(318, 56))
	tr.name = "Training"
	tr.pressed.connect(_play.bind("training"))
	v.add_child(tr)
	var vs := UIKit.button("Play VS Bots", "friends", false, 24, Vector2(318, 56))
	vs.name = "PlayBots"
	vs.pressed.connect(_play.bind("bots"))
	v.add_child(vs)
	_mode_label = UIKit.label("", 22, UIKit.MUTED, false, "bold")
	_mode_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_mode_label)
	var play := UIKit.button("PLAY", "", true, 62, Vector2(318, 104))
	play.name = "Play"
	play.pressed.connect(func() -> void:
		Sfx.play("ui_play")
		_play(GameState.mode_id))
	v.add_child(play)
	UIKit.pop_in(v, Vector2(0, 50), 0.18)


func _build_hero_tag(p: Control) -> void:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	v.grow_vertical = Control.GROW_DIRECTION_BEGIN
	p.add_child(v)
	_hero_tag = HBoxContainer.new()
	_hero_tag.add_theme_constant_override("separation", 12)
	v.add_child(_hero_tag)
	_fill_hero_tag()
	UIKit.pop_in(v, Vector2(0, 40), 0.2)


func _fill_hero_tag() -> void:
	var hero := HeroRegistry.hero(GameState.hero_id)
	for c in _hero_tag.get_children():
		_hero_tag.remove_child(c)
		c.queue_free()
	_hero_tag.add_child(UIKit.label(hero.display_name, 50, UIKit.WHITE, true))
	_hero_tag.add_child(UIKit.tag(hero.role, hero.accent.lightened(0.25)))
	var ins := UIKit.button("Inspect", "inspect", false, 22, Vector2(160, 52))
	ins.name = "Inspect"
	ins.pressed.connect(_set_inspect.bind(true))
	_hero_tag.add_child(ins)
	_avatar.texture = hero.portrait
	_news_title.text = "%s: %s" % [hero.display_name, Localization.t(hero.title)]
	_news_text.text = hero.description


func _build_inspect_bar() -> void:
	_inspect_bar = Control.new()
	_inspect_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_inspect_bar)
	UIKit.fit_safe_area(_inspect_bar)
	var back := UIKit.button("Back", "back", false, 26, Vector2(140, 60))
	back.name = "Back"
	back.pressed.connect(_set_inspect.bind(false))
	_inspect_bar.add_child(back)
	var hint := UIKit.label("Swipe to turn, pinch to zoom, tap for a move, double tap to reset.", 22, UIKit.MUTED)
	hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hint.offset_top = 16
	hint.add_theme_constant_override("outline_size", 8)
	hint.add_theme_color_override("font_outline_color", Color(0, 0.05, 0.03, 0.9))
	_inspect_bar.add_child(hint)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	row.grow_horizontal = Control.GROW_DIRECTION_BOTH
	row.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_inspect_bar.add_child(row)
	for a: Array in [["–", func() -> void: stage.change_zoom(-0.34)], ["Emote", func() -> void: stage.play_unique_idle()], ["Weapon", func() -> void: stage.show_weapon(not stage.weapon_view)], ["+", func() -> void: stage.change_zoom(0.34)]]:
		var b := UIKit.button(a[0], "", false, 30, Vector2(96, 60))
		b.pressed.connect(a[1])
		row.add_child(b)
	_inspect_bar.visible = false


func _set_inspect(on: bool) -> void:
	stage.inspecting = on
	stage.zoom = 0.0
	if stage.weapon_view:
		stage.show_weapon(false)
	_inspect_bar.visible = on
	var tw := create_tween()
	if not on:
		_ui.visible = true
	tw.tween_property(_ui, "modulate:a", 0.0 if on else 1.0, 0.22)
	if on:
		tw.tween_callback(func() -> void: _ui.visible = false)


func _refresh() -> void:
	if _built:
		var h := HeroRegistry.hero(GameState.hero_id)
		_news_title.text = "%s: %s" % [h.display_name, Localization.t(h.title)]
	_name.text = GameState.username
	_level.text = Localization.f("Level %d", GameState.level)
	_xp.max_value = GameState.xp_needed()
	if _shown_xp < 0:
		_xp.value = 0
	if _shown_xp != GameState.xp:
		_shown_xp = GameState.xp
		UIKit.glide(_xp, GameState.xp, 0.9)
	_bits.text = str(GameState.bits)
	var m := HeroRegistry.mode(GameState.mode_id)
	_mode_label.text = "%s – %s" % [Localization.t(m.name), Localization.t(m.map)]
	_notice_dot.visible = GameState.MISSIONS.any(GameState.mission_ready)


func _play(mode_id: String) -> void:
	if mode_id == "bots":
		_open_bots()
		return
	GameState.match_config = null
	GameState.roster = []
	var m := HeroRegistry.mode(mode_id)
	if m.available:
		Router.go(m.scene, m.map, "Hold the attack button and drag to aim while you fire.")


func _open_bots() -> void:
	if _setup:
		return
	_close_overlay()
	_setup = MatchSetup.new()
	_setup.closed.connect(func() -> void:
		_setup = null
		_fill_hero_tag()
		if stage.visual.hero.id != GameState.hero_id:
			stage.show_hero(HeroRegistry.hero(GameState.hero_id)))
	_root.add_child(_setup)


# ------------------------------------------------------------ overlays
func _overlay_box(title: String, width := 900.0) -> VBoxContainer:
	_close_overlay()
	var dim := ColorRect.new()
	dim.color = Color(0.005, 0.02, 0.018, 0.78)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)
	_overlay = dim
	dim.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			_close_overlay())
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", CutPlate.make(Color(0.10, 0.115, 0.145, 0.985), Color(0.045, 0.052, 0.070, 0.985), Color(UIKit.GREEN, 0.40), 22, Color.TRANSPARENT, Vector2(24, 18)))
	p.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BOTH
	p.custom_minimum_size.x = width
	dim.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	p.add_child(v)
	var h := HBoxContainer.new()
	v.add_child(h)
	var t := UIKit.label(title, 42, UIKit.WHITE, true)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(t)
	var x := UIKit.button("", "close", false, 22, Vector2(62, 56))
	x.name = "Close"
	x.pressed.connect(_close_overlay)
	h.add_child(x)
	dim.modulate.a = 0.0
	create_tween().tween_property(dim, "modulate:a", 1.0, 0.16)
	p.resized.connect(func() -> void: p.pivot_offset = p.size * 0.5)
	p.scale = Vector2.ONE * 0.94
	create_tween().tween_property(p, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return v


func _close_overlay() -> void:
	if _overlay:
		_overlay.queue_free()
		_overlay = null


func _wrap(text: String, size := 21, color := UIKit.MUTED) -> Label:
	var l := UIKit.label(text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 200
	return l


func _card(parent: Control, hi := false) -> VBoxContainer:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel", CutPlate.make(Color(1, 1, 1, 0.075), Color(1, 1, 1, 0.035), UIKit.GREEN if hi else Color(1, 1, 1, 0.06), 12, UIKit.GREEN if hi else Color(UIKit.PURPLE, 0.8), Vector2(18, 10)))
	parent.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	p.add_child(v)
	return v


func _coming_soon(title: String, icon_name: String, text: String) -> void:
	var v := _overlay_box(title, 620)
	var c := _card(v)
	c.add_child(UIKit.texture(UIKit.icon(icon_name), 84, Color(UIKit.GREEN, 0.7)))
	var row := CenterContainer.new()
	row.add_child(UIKit.tag("Coming soon"))
	c.add_child(row)
	var l := _wrap(text, 23)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	c.add_child(l)


func _open_heroes() -> void:
	if _heroes:
		return
	_heroes = HeroMenu.new()
	_heroes.stage = stage
	_heroes.hero_selected.connect(func(id: String) -> void:
		GameState.select_hero(id)
		_fill_hero_tag())
	_heroes.try_hero.connect(func(id: String) -> void:
		GameState.select_hero(id)
		_play("training"))
	_heroes.closed.connect(func() -> void:
		_heroes = null
		_ui.visible = true
		create_tween().tween_property(_ui, "modulate:a", 1.0, 0.2)
		if stage.visual.hero.id != GameState.hero_id:
			stage.show_hero(HeroRegistry.hero(GameState.hero_id)))
	_ui.visible = false
	_ui.modulate.a = 0.0
	_root.add_child(_heroes)


## The menu steps aside so the uncovered part of the screen is a clean live preview.
func _open_settings() -> void:
	var sp := SettingsPanel.new()
	_ui.visible = false
	stage.framing = -3.0
	sp.tree_exited.connect(func() -> void:
		if is_inside_tree():
			_ui.visible = true
			stage.framing = 0.0)
	_root.add_child(sp)


func _open_modes() -> void:
	var v := _overlay_box("MODES", 860)
	for m: Dictionary in HeroRegistry.MODES:
		var c := _card(v, m.id == GameState.mode_id)
		var r := HBoxContainer.new()
		r.add_theme_constant_override("separation", 16)
		c.add_child(r)
		var tx := VBoxContainer.new()
		tx.add_theme_constant_override("separation", 0)
		tx.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r.add_child(tx)
		tx.add_child(UIKit.label(m.name, 27, UIKit.WHITE if m.available else Color(UIKit.WHITE, 0.55), false, "bold"))
		tx.add_child(UIKit.label(m.desc, 20, UIKit.MUTED))
		if m.available:
			var b := UIKit.button("Play", "", true, 24, Vector2(130, 52))
			b.pressed.connect(func() -> void:
				GameState.mode_id = m.id
				GameState.save_profile()
				_close_overlay()
				_play(m.id))
			r.add_child(b)
		else:
			r.add_child(UIKit.tag("Coming soon"))


func _open_missions() -> void:
	var v := _overlay_box("MISSIONS", 860)
	for m: Dictionary in GameState.MISSIONS:
		var ready_now := GameState.mission_ready(m)
		var c := _card(v, ready_now)
		var r := HBoxContainer.new()
		r.add_theme_constant_override("separation", 18)
		c.add_child(r)
		var tx := VBoxContainer.new()
		tx.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r.add_child(tx)
		tx.add_child(UIKit.label(m.title, 26, UIKit.WHITE, false, "bold"))
		var n: int = mini(int(GameState.stats.get(m.stat, 0)), m.goal)
		tx.add_child(UIKit.label("%s  (%d / %d)" % [Localization.t(m.desc), n, m.goal], 20, UIKit.MUTED))
		var b := UIKit.bar(UIKit.GREEN, 8)
		b.max_value = m.goal
		b.value = n
		tx.add_child(b)
		if GameState.claimed.has(m.id):
			r.add_child(UIKit.tag("Claimed", UIKit.MUTED))
		else:
			var cl := UIKit.button(Localization.f("Claim %d", m.bits), "bits", ready_now, 22, Vector2(170, 52))
			cl.disabled = not ready_now
			cl.pressed.connect(func() -> void:
				GameState.claim(m)
				_open_missions())
			r.add_child(cl)


func _open_inventory() -> void:
	_coming_soon("INVENTORY", "inventory", "Skins, orb styles and emotes will live here once customization arrives.")


func _open_friends() -> void:
	_coming_soon("FRIENDS", "friends", "Friends and parties arrive together with online play. This version is fully offline.")


func _open_updates() -> void:
	var v := _overlay_box("GAME UPDATES", 760)
	for u: Array in [["Version 0.4 – Play VS Bots", "Offline matches from 1v1 to 5v5 and Free For All against bots that see, hear, take cover and work as a team. Five levels, team commands, scoreboard and match history."], ["Version 0.3 – The Visual Update", "New hero models, faces and hair. A rebuilt lobby and VINE ARENA with four times of day. New ultimate effects, Arabic, and graphics settings from Low to Ultra."], ["Next", "Control Point, 5v5."]]:
		var c := _card(v)
		c.add_child(UIKit.label(u[0], 26, UIKit.GREEN, false, "bold"))
		c.add_child(_wrap(u[1]))


func _open_notifications() -> void:
	var v := _overlay_box("NOTIFICATIONS", 680)
	var any := false
	for m: Dictionary in GameState.MISSIONS:
		if GameState.mission_ready(m):
			any = true
			var c := _card(v, true)
			c.add_child(UIKit.label(Localization.f("%s complete", Localization.t(m.title)), 26, UIKit.WHITE, false, "bold"))
			c.add_child(_wrap("Your reward is waiting in Missions."))
	if not any:
		_card(v).add_child(_wrap("Nothing new. Finish a mission in the Training Ground and its reward shows up here.", 23))


## Last offline matches, newest first.
func _history(v: Control) -> void:
	v.add_child(UIKit.label("Match history", 24, UIKit.WHITE, false, "bold"))
	var all := MatchHistory.load_all()
	if all.is_empty():
		v.add_child(UIKit.label("No matches yet.", 20, UIKit.MUTED))
		return
	var s := ScrollContainer.new()
	s.name = "History"
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.custom_minimum_size.y = 216
	v.add_child(s)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	s.add_child(list)
	for m: Dictionary in all:
		var tone: Color = {"victory": UIKit.GREEN, "defeat": UIKit.EMBER}.get(m.outcome, UIKit.GOLD)
		var r := HBoxContainer.new()
		r.add_theme_constant_override("separation", 14)
		list.add_child(r)
		r.add_child(MatchUi.portrait(m.hero, 46, tone))
		var cells := [[Localization.t(String(m.outcome).capitalize()), 104, tone], ["%d : %d" % [m.score[0], m.score[1]], 92, UIKit.WHITE], [Localization.t("Free For All") if m.mode == "ffa" else "%d" % m.players + " " + Localization.t("players"), 130, UIKit.MUTED], [Localization.t(AIDifficulty.NAMES[clampi(int(m.difficulty), 0, 4)]), 110, UIKit.MUTED], ["%d / %d / %d" % [m.eliminations, m.deaths, m.assists], 120, UIKit.WHITE], [String(m.date).replace("T", " "), 150, UIKit.MUTED]]
		for c: Array in cells:
			var l := UIKit.label(c[0], 20, c[2], false, "bold")
			l.custom_minimum_size.x = c[1]
			l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			r.add_child(l)


func _open_profile() -> void:
	var v := _overlay_box("PROFILE", 860)
	var c := _card(v)
	c.add_child(UIKit.label("Username", 22, UIKit.MUTED))
	var e := LineEdit.new()
	e.text = GameState.username
	e.max_length = 14
	e.add_theme_font_size_override("font_size", 28)
	c.add_child(e)
	var s: Dictionary = GameState.stats
	c.add_child(UIKit.label(Localization.f("%d eliminations     %d hits     %d damage", [s.eliminations, s.hits, s.damage]), 22, UIKit.WHITE, false, "bold"))
	var b := UIKit.button("Save name", "", true, 24, Vector2(200, 56))
	_history(v)
	b.pressed.connect(func() -> void:
		GameState.set_username(e.text)
		GameState.save_profile()
		_close_overlay())
	v.add_child(b)
