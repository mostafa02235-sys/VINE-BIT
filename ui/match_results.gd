class_name MatchResults
extends ColorRect
## Animated end of a match: outcome, awards, own performance, full table, play again or lobby.

signal again
signal leave

var game: MatchGame
var _pages: Array[Control] = []
var _tabs: Segmented


func setup(g: MatchGame) -> void:
	game = g


func _ready() -> void:
	name = "MatchResults"
	color = Color(0.020, 0.026, 0.038, 0.95)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	layout_direction = Control.LAYOUT_DIRECTION_APPLICATION_LOCALE
	var r := game.result
	var tone: Color = {"victory": UIKit.GREEN, "defeat": UIKit.EMBER, "draw": UIKit.GOLD}[r.outcome]
	var band := ColorRect.new()
	band.color = Color(tone, 0.16)
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(band)
	band.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	band.offset_bottom = 118
	var safe := Control.new()
	safe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(safe)
	UIKit.fit_safe_area(safe)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.add_theme_constant_override("separation", 10)
	safe.add_child(v)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 26)
	v.add_child(top)
	var title := UIKit.label(String(r.outcome).to_upper(), 82, tone, true)
	title.name = "Outcome"
	top.add_child(title)
	var s := UIKit.label(_score(), 54, UIKit.WHITE, true)
	s.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(s)
	_tabs = Segmented.new().setup(["Summary", "Scoreboard"], 150, 52)
	_tabs.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_tabs.picked.connect(_show)
	top.add_child(_tabs)
	var body := Control.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(body)
	_pages = [_summary(), _table()]
	for p in _pages:
		body.add_child(p)
		p.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_END
	foot.add_theme_constant_override("separation", 14)
	v.add_child(foot)
	var gain := UIKit.label(Localization.f("+%d XP   +%d bits", [r.xp, r.bits]), 30, UIKit.GOLD, false, "bold")
	gain.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(gain)
	var l := UIKit.button("Return to Lobby", "home", false, 26, Vector2(260, 64))
	l.name = "ToLobby"
	l.pressed.connect(func() -> void: leave.emit())
	foot.add_child(l)
	var a := UIKit.button("Play Again", "", true, 32, Vector2(240, 64))
	a.name = "PlayAgain"
	a.pressed.connect(func() -> void: again.emit())
	foot.add_child(a)
	_show(0)
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.35)
	title.resized.connect(func() -> void: title.pivot_offset = title.size * 0.5)
	title.scale = Vector2.ONE * 1.7
	create_tween().tween_property(title, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Sfx.play("ult_ready" if r.outcome == "victory" else "ui_play", -3)


func _score() -> String:
	if game.is_ffa():
		var place := 1
		for t: int in game.scores:
			if t != 0 and game.scores[t] > game.scores[0]:
				place += 1
		return Localization.f("Place %d of %d", [place, game.scores.size()])
	return "%d : %d" % [game.scores[0], game.rival_score(0)]


func _show(i: int) -> void:
	_tabs.mark(i)
	for k in _pages.size():
		_pages[k].visible = k == i


func _summary() -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var st := game.stats
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	v.add_child(row)
	var list := [["MVP", st.best("rating"), "", UIKit.GOLD], ["Most eliminations", st.best("eliminations"), "eliminations", UIKit.EMBER], ["Best damage", st.best("dealt"), "dealt", UIKit.PURPLE], ["Best defender", st.best("blocked"), "blocked", Color("4fb4ff")]]
	for i in list.size():
		var a: Array = list[i]
		var e: MatchStats.Entry = a[1]
		# an award needs something to show for it
		var ok: bool = e != null and (a[2] == "" or float(e.get(a[2])) > 0.0)
		var card := _award(a[0], e if ok else null, ("%d / %d / %d" % [e.eliminations, e.deaths, e.assists]) if a[2] == "" else str(int(e.get(a[2]))), a[3])
		row.add_child(card)
		UIKit.pop_in(card, Vector2.ZERO, 0.35 + i * 0.16)
	var me := st.of(game.player)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UIKit.panel(UIKit.GREEN))
	v.add_child(p)
	var c := VBoxContainer.new()
	p.add_child(c)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	c.add_child(head)
	head.add_child(MatchUi.portrait(me.hero_id, 54))
	var t := UIKit.label("YOUR PERFORMANCE", 26, UIKit.WHITE, true)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	head.add_child(t)
	head.add_child(UIKit.label(Localization.f("Match time %s", MatchUi.clock(game.played)), 22, UIKit.MUTED))
	var g := HBoxContainer.new()
	g.add_theme_constant_override("separation", 8)
	c.add_child(g)
	var melee := me.hero_id == "raven" or me.shots == 0
	for n: Array in [["Eliminations", me.eliminations, "%d"], ["Deaths", me.deaths, "%d"], ["Assists", me.assists, "%d"], ["Damage", me.dealt, "%d"], ["Received", me.taken, "%d"], ["Blocked", me.blocked, "%d"], ["Healing", me.healing, "%d"], ["Ultimates", me.ultimates, "%d"], ["Accuracy", me.accuracy() * 100.0, "-" if melee else "%d%%"]]:
		var b := VBoxContainer.new()
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_constant_override("separation", -4)
		g.add_child(b)
		var num := UIKit.label("0", 36, UIKit.WHITE, true)
		num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.add_child(num)
		var cap := UIKit.label(n[0], 18, UIKit.MUTED)
		cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.add_child(cap)
		var form: String = n[2]
		if form == "-":
			num.text = form
		else:
			create_tween().tween_method(func(x: float) -> void: num.text = form % roundi(x), 0.0, float(n[1]), 0.9).set_delay(0.5)
	if game.config.adaptive:
		c.add_child(UIKit.label(Localization.f("Next match level: %s", Localization.t(AIDifficulty.NAMES[roundi(AdaptiveDifficulty.level_for(game.config))])), 20, UIKit.GOLD))
	return v


func _award(title: String, e: MatchStats.Entry, value: String, tone: Color) -> Control:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel", CutPlate.make(Color(tone.darkened(0.6), 0.9), Color(0.05, 0.06, 0.08, 0.95), Color(tone, 0.7), 16, tone, Vector2(18, 12)))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	p.add_child(h)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	if e:
		h.add_child(MatchUi.portrait(e.hero_id, 92, game.color_of(e.team)))
	h.add_child(v)
	v.add_child(UIKit.label(title, 22, tone.lightened(0.3), false, "bold"))
	if e:
		v.add_child(MatchUi.name_tag(e.name, e.bot, 24))
		v.add_child(UIKit.label(value, 30, UIKit.WHITE, true))
	else:
		v.add_child(UIKit.label("Nobody this time", 20, UIKit.MUTED))
	return p


func _table() -> Control:
	var s := ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var b := Scoreboard.new()
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.add_child(b)
	b.setup(game, false)
	return s
