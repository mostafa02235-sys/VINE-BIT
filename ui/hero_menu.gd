class_name HeroMenu
extends Control
## Full-screen HEROES section over the live 3D stage: portrait cards, stats, abilities, try and select.

signal hero_selected(id: String)
signal try_hero(id: String)
signal closed

var stage: LobbyStage
var _current := ""
var _cards := {}
var _info: VBoxContainer
var _select: Button
var _fingers := {}
var _tab := "Abilities"


func _ready() -> void:
	theme = UIKit.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var touch := Control.new()
	add_child(touch)
	touch.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	touch.gui_input.connect(_on_touch)
	var shade := TextureRect.new()
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.42, 0.62])
	g.colors = PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0.008, 0.025, 0.02, 0.9)])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	shade.texture = gt
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var safe := Control.new()
	safe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(safe)
	UIKit.fit_safe_area(safe)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 20)
	safe.add_child(head)
	var back := UIKit.button("Back", "back", false, 26, Vector2(140, 60))
	back.name = "CloseHeroes"
	back.pressed.connect(close)
	head.add_child(back)
	head.add_child(UIKit.label("HEROES", 46, UIKit.WHITE, true))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	row.grow_vertical = Control.GROW_DIRECTION_BEGIN
	safe.add_child(row)
	var i := 0
	for id: String in HeroRegistry.HEROES:
		var c := HeroCard.new()
		c.setup(HeroRegistry.hero(id), false, 158)
		c.name = "Card_" + id
		c.pressed.connect(show_hero.bind(id))
		row.add_child(c)
		_cards[id] = c
		i += 1
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 8)
	safe.add_child(right)
	right.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	right.offset_left = -600
	_info = VBoxContainer.new()
	_info.add_theme_constant_override("separation", 6)
	_info.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(_info)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 12)
	right.add_child(actions)
	var t := UIKit.button("Try hero", "target", false, 27, Vector2(230, 76))
	t.name = "TryHero"
	t.pressed.connect(func() -> void: try_hero.emit(_current))
	actions.add_child(t)
	_select = UIKit.button("", "", true, 34, Vector2(0, 76))
	_select.name = "SelectHero"
	_select.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_select.pressed.connect(func() -> void:
		Sfx.play("ui_play", -4)
		hero_selected.emit(_current)
		_refresh_select())
	actions.add_child(_select)
	stage.framing = 0.42
	stage.inspecting = true
	show_hero(GameState.hero_id, false)
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.25)


func close() -> void:
	stage.framing = 0.0
	stage.inspecting = false
	stage.zoom = 0.0
	closed.emit()
	queue_free()


func show_hero(id: String, animated := true) -> void:
	if id == _current:
		return
	_current = id
	for k: String in _cards:
		_cards[k].mark(k == id)
	if stage.visual.hero.id != id:
		stage.show_hero(HeroRegistry.hero(id), animated)
	_fill()
	_refresh_select()


func _refresh_select() -> void:
	var on := GameState.hero_id == _current
	_select.text = "SELECTED" if on else "SELECT HERO"
	_select.disabled = on


func _fill() -> void:
	for c in _info.get_children():
		_info.remove_child(c)
		c.queue_free()
	var h := HeroRegistry.hero(_current)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 14)
	_info.add_child(top)
	top.add_child(UIKit.label(h.display_name, 58, UIKit.WHITE, true))
	top.add_child(UIKit.tag(h.role, h.accent.lightened(0.25)))
	_info.add_child(_wrap(h.description, 20))
	_stat("Health", "%d HP" % h.max_health, h.max_health / 900.0, h.accent)
	_stat("Damage", "%d / 10" % h.damage_rating, h.damage_rating / 10.0, h.accent)
	_stat("Mobility", "%s m/s" % str(h.walk_speed), h.mobility_rating / 10.0, h.accent)
	_stat("Difficulty", ["Easy", "Medium", "Hard"][h.difficulty - 1], h.difficulty / 3.0, h.accent)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 10)
	_info.add_child(tabs)
	for t in ["Abilities", "Skins"]:
		var b := UIKit.button(t, "", false, 20, Vector2(130, 42))
		b.add_theme_color_override("font_color", UIKit.GREEN if t == _tab else UIKit.MUTED)
		b.pressed.connect(func() -> void:
			_tab = t
			_fill())
		tabs.add_child(b)
	if _tab == "Skins":
		var r := HBoxContainer.new()
		r.add_theme_constant_override("separation", 12)
		_info.add_child(r)
		r.add_child(UIKit.tag("Coming soon"))
		_info.add_child(_wrap("New outfits for %s will appear here in a later update." % h.display_name, 20))
	else:
		_ability(h.primary, "Primary", h)
		_ability(h.abilities[0], "%d s" % h.abilities[0].cooldown, h)
		_ability(h.abilities[1], "%d s" % h.abilities[1].cooldown, h)
		_ability(h.passive, "Passive", h)
		_ability(h.abilities[2], "Ultimate", h)
	_info.modulate.a = 0.0
	create_tween().tween_property(_info, "modulate:a", 1.0, 0.25)


func _wrap(text: String, size_px := 18) -> Label:
	var l := UIKit.label(text, size_px, UIKit.MUTED)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 200
	return l


func _stat(label: String, value: String, k: float, color: Color) -> void:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 12)
	_info.add_child(r)
	var a := UIKit.label(label, 21)
	a.custom_minimum_size.x = 92
	r.add_child(a)
	var b := UIKit.bar(color, 11)
	b.max_value = 1.0
	b.step = 0.0
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.add_child(b)
	b.create_tween().tween_property(b, "value", k, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var v := UIKit.label(value, 21, UIKit.WHITE, false, "bold")
	v.custom_minimum_size.x = 84
	r.add_child(v)


func _ability(a: AbilityData, kind: String, h: HeroData) -> void:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 12)
	_info.add_child(r)
	var box := PanelContainer.new()
	var s := UIKit.plate(UIKit.GOLD.darkened(0.55) if a.is_ultimate else h.accent.darkened(0.62), 0, 8)
	s.set_content_margin_all(7)
	box.add_theme_stylebox_override("panel", s)
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.add_child(UIKit.texture(a.icon, 32))
	r.add_child(box)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", -4)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.add_child(v)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	v.add_child(top)
	top.add_child(UIKit.label(a.display_name, 21, UIKit.WHITE, false, "bold"))
	top.add_child(UIKit.label(kind, 18, UIKit.GOLD if a.is_ultimate else h.accent.lightened(0.35), false, "bold"))
	v.add_child(_wrap(a.description, 17))


func _on_touch(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		if e.pressed:
			_fingers[e.index] = e.position
		else:
			_fingers.erase(e.index)
		stage.touching = not _fingers.is_empty()
	elif e is InputEventScreenDrag:
		if _fingers.size() >= 2:
			for i: int in _fingers:
				if i != e.index:
					var other: Vector2 = _fingers[i]
					stage.change_zoom((e.position.distance_to(other) - (_fingers.get(e.index, e.position) as Vector2).distance_to(other)) * 0.0032)
					break
		else:
			stage.rotate_hero(e.relative.x)
		_fingers[e.index] = e.position
	elif e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		stage.change_zoom(0.12 if e.button_index == MOUSE_BUTTON_WHEEL_UP else -0.12)
