class_name MatchSetup
extends ColorRect
## PLAY VS BOTS: step 1 match options, step 2 hero. Then TeamIntro shows the line-up and loads the map.

signal closed

var c: MatchConfig
var _safe := Control.new()
var _page: Control
var _marks: Array[Callable] = []
var _step := 0


func _ready() -> void:
	theme = UIKit.theme()
	color = Color(0.022, 0.028, 0.040, 0.95)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_safe)
	_safe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.fit_safe_area(_safe)
	c = MatchConfig.from_dict(GameState.match_setup)
	_show_options()


## Android back button: one step back, then close.
func back() -> void:
	if _step == 1:
		_show_options()
	else:
		_save()
		closed.emit()
		queue_free()


func _save() -> void:
	GameState.match_setup = c.to_dict()
	GameState.save_profile()


func _frame(title: String, next: String, go: Callable) -> Control:
	if _page:
		_page.visible = false # freed later: one of its buttons is being handled right now
		_page.queue_free()
	_marks.clear()
	var v := VBoxContainer.new()
	_page = v
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.add_theme_constant_override("separation", 10)
	_safe.add_child(v)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 18)
	v.add_child(h)
	var b := UIKit.button("Back", "back", false, 24, Vector2(140, 56))
	b.name = "SetupBack"
	b.pressed.connect(back)
	h.add_child(b)
	var t := UIKit.label(title, 46, UIKit.WHITE, true)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(t)
	var n := UIKit.button(next, "", true, 30, Vector2(270, 62))
	n.name = "SetupNext"
	n.pressed.connect(go)
	h.add_child(n)
	var body := Control.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(body)
	return body


# ------------------------------------------------------------------ step 1
func _show_options() -> void:
	_step = 0
	var body := _frame("PLAY VS BOTS", "CHOOSE HERO", _show_heroes)
	var cols := HBoxContainer.new()
	cols.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cols.add_theme_constant_override("separation", 20)
	body.add_child(cols)
	var left := _column(cols)
	var right := _column(cols)

	var names := MatchConfig.FORMATS.map(func(f: Array) -> String: return f[0])
	_choice(left, "Mode", names + ["Free For All"], func() -> int:
		if c.mode == "ffa":
			return 5
		for i in 5:
			if c.friends == MatchConfig.FORMATS[i][1] and c.enemies == MatchConfig.FORMATS[i][2]:
				return i
		return -1, func(i: int) -> void:
		if i == 5:
			c.mode = "ffa"
			c.enemies = 7
			c.limit = 20
		else:
			if c.mode == "ffa":
				c.limit = 30
			c.mode = "tdm"
			c.friends = MatchConfig.FORMATS[i][1]
			c.enemies = MatchConfig.FORMATS[i][2], "Mode")
	var counts := HBoxContainer.new()
	counts.add_theme_constant_override("separation", 30)
	left.add_child(counts)
	_stepper(counts, "Friendly bots", func() -> int: return 0 if c.mode == "ffa" else c.friends, func(d: int) -> void:
		if c.mode != "ffa":
			c.friends = clampi(c.friends + d, 0, 7), "Friends")
	_stepper(counts, "Enemy bots", func() -> int: return c.enemies, func(d: int) -> void: c.enemies = clampi(c.enemies + d, 1, 15 if c.mode == "ffa" else 8), "Enemies")
	_choice(left, "Difficulty", AIDifficulty.NAMES, func() -> int: return c.difficulty, func(i: int) -> void: c.difficulty = i, "Difficulty")
	var kinds: Array = [""] + AIPersonality.TYPES.keys()
	_choice(left, "Bot personalities", ["Mixed"] + AIPersonality.TYPES.keys().map(func(k: String) -> String: return AIPersonality.NAMES[k]), func() -> int: return kinds.find(c.personality), func(i: int) -> void: c.personality = kinds[i], "Personality", 4)

	_numbers(right, "Match length (minutes)", [3.0, 5.0, 8.0, 12.0], "minutes", "Minutes")
	_numbers(right, "Elimination limit", [10, 20, 30, 50], "limit", "Limit")
	_numbers(right, "Respawn time (seconds)", [3.0, 5.0, 8.0], "respawn_time", "Respawn")
	_choice(right, "Time of day", ["Sunrise", "Day", "Sunset", "Night"], func() -> int: return c.time_of_day, func(i: int) -> void: c.time_of_day = i, "TimeOfDay")
	var sw := GridContainer.new()
	sw.columns = 1
	sw.add_theme_constant_override("v_separation", 6)
	right.add_child(sw)
	_toggle(sw, "Adapt difficulty to my play", "adaptive")
	_toggle(sw, "Friendly fire", "friendly_fire")
	_toggle(sw, "Unlimited ultimates (practice)", "unlimited_ultimate")
	_refresh()


func _column(parent: Control) -> VBoxContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UIKit.panel(Color.TRANSPARENT, Color(1, 1, 1, 0.09), 16, Vector2(20, 12)))
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	p.add_child(v)
	return v


func _refresh() -> void:
	for m in _marks:
		m.call()


func _choice(parent: Control, title: String, names: Array, get_i: Callable, set_i: Callable, id: String, per_row := 6) -> void:
	var v := VBoxContainer.new()
	v.name = id
	v.add_theme_constant_override("separation", 4)
	parent.add_child(v)
	v.add_child(UIKit.label(title, 20, UIKit.MUTED))
	var start := 0
	while start < names.size():
		var part := names.slice(start, start + per_row)
		var s := Segmented.new().setup(part, 84, 52)
		for b in s.buttons:
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var from := start
		s.picked.connect(func(i: int) -> void:
			set_i.call(from + i)
			_refresh())
		v.add_child(s)
		_marks.append(func() -> void: s.mark(int(get_i.call()) - from))
		start += per_row


func _numbers(parent: Control, title: String, values: Array, key: String, id: String) -> void:
	_choice(parent, title, values.map(func(x: Variant) -> String: return str(int(x))), func() -> int:
		for i in values.size():
			if is_equal_approx(values[i], c.get(key)):
				return i
		return -1, func(i: int) -> void: c.set(key, values[i]), id)


func _stepper(parent: Control, title: String, value: Callable, change: Callable, id: String) -> void:
	var v := VBoxContainer.new()
	v.name = id
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 4)
	parent.add_child(v)
	v.add_child(UIKit.label(title, 20, UIKit.MUTED))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	v.add_child(h)
	var n := UIKit.label("", 30, UIKit.WHITE, true)
	n.custom_minimum_size.x = 60
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for d: int in [-1, 1]:
		var b := UIKit.button("–" if d < 0 else "+", "", false, 28, Vector2(70, 50))
		b.name = "Less" if d < 0 else "More"
		b.pressed.connect(func() -> void:
			change.call(d)
			_refresh())
		h.add_child(b)
		if d < 0:
			h.add_child(n)
	_marks.append(func() -> void: n.text = str(value.call()))


func _toggle(parent: Control, title: String, key: String) -> void:
	var r := HBoxContainer.new()
	r.name = key.to_pascal_case()
	parent.add_child(r)
	var l := UIKit.label(title, 22, UIKit.WHITE, false, "bold")
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	r.add_child(l)
	var g := Segmented.new().setup(["Off", "On"], 78, 42)
	g.picked.connect(func(i: int) -> void:
		c.set(key, i == 1)
		_refresh())
	r.add_child(g)
	_marks.append(func() -> void: g.mark(1 if c.get(key) else 0))


# ------------------------------------------------------------------ step 2
func _show_heroes() -> void:
	_step = 1
	_save()
	var body := _frame("CHOOSE YOUR HERO", "START MATCH", _start)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.add_theme_constant_override("separation", 14)
	body.add_child(v)
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 16)
	v.add_child(row)
	for id: String in HeroRegistry.HEROES:
		var h := HeroRegistry.hero(id)
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 6)
		row.add_child(col)
		var card := HeroCard.new()
		card.name = "Pick_" + id
		card.setup(h, false, 300)
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		card.pressed.connect(func() -> void:
			c.random_hero = false
			GameState.select_hero(id)
			_refresh())
		col.add_child(card)
		_marks.append(func() -> void: card.mark(not c.random_hero and GameState.hero_id == id))
		var l := UIKit.label(Localization.t(h.role) + "  ·  " + Localization.f("%d health", int(h.max_health)), 20, h.accent.lightened(0.3), false, "bold")
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(l)
	var any := UIKit.button("Random hero", "ricochet", false, 24, Vector2(260, 54))
	any.name = "RandomHero"
	any.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	any.toggle_mode = true
	any.pressed.connect(func() -> void:
		c.random_hero = any.button_pressed
		_refresh())
	_marks.append(func() -> void: any.set_pressed_no_signal(c.random_hero))
	v.add_child(any)
	v.add_child(UIKit.label("Heroes the bots may use", 20, UIKit.MUTED))
	var bots := HBoxContainer.new()
	bots.add_theme_constant_override("separation", 12)
	v.add_child(bots)
	for id: String in HeroRegistry.HEROES:
		var b := UIKit.button(HeroRegistry.hero(id).display_name, "", false, 22, Vector2(0, 50))
		b.name = "Bots_" + id
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func() -> void:
			var list: Array = c.heroes.duplicate() if not c.heroes.is_empty() else HeroRegistry.HEROES.keys()
			if list.has(id):
				list.erase(id)
			else:
				list.append(id)
			# nobody left means everybody again
			c.heroes = [] if list.size() in [0, HeroRegistry.HEROES.size()] else list
			_refresh())
		bots.add_child(b)
		var off_color := Color(0.55, 0.58, 0.62)
		_marks.append(func() -> void:
			var on := c.heroes.is_empty() or c.heroes.has(id)
			b.modulate = Color.WHITE if on else off_color
			b.icon = UIKit.icon("friends" if on else "close")
			b.expand_icon = true
			b.add_theme_constant_override("icon_max_width", 26))
	_refresh()


func _start() -> void:
	_save()
	GameState.mode_id = "bots"
	GameState.save_profile()
	TeamIntro.open(get_parent(), MatchConfig.from_dict(c.to_dict()))
