class_name UIKit
## Shared look: charcoal, electric green, white, purple as second voice. Cut corners, condensed bold type.
## The components live next to this file: CutPlate, Segmented, Shine, HeroCard.

const INK := Color("07090d")
const CHARCOAL := Color("14181f")
const PLATE := Color(0.060, 0.070, 0.090, 0.88)
const PLATE_HI := Color(0.115, 0.135, 0.165, 0.94)
const PURPLE := Color("a06bff")
const GREEN := Color("38ff6e")
const GREEN_DIM := Color("1c8f43")
const WHITE := Color("f4fff7")
const MUTED := Color("a9b4c0")
const EMBER := Color("ff4630")
const GOLD := Color("ffd257")

static var _bold: Font
static var _semi: Font
static var _black: Font
static var _theme: Theme


static func font(kind := "bold") -> Font:
	if _bold == null:
		_bold = load("res://ui/fonts/BarlowCondensed-Bold.ttf")
		_semi = load("res://ui/fonts/BarlowCondensed-SemiBold.ttf")
		_black = load("res://ui/fonts/BarlowCondensed-BlackItalic.ttf")
		# Barlow has no Arabic letters; Cairo takes over for those
		for p: Array in [[_bold, "Bold"], [_semi, "SemiBold"], [_black, "Black"]]:
			var ar: Array[Font] = [load("res://ui/fonts/Cairo-%s-Arabic.ttf" % p[1])]
			(p[0] as Font).fallbacks = ar
	return {"bold": _bold, "semi": _semi, "black": _black}[kind]


static func icon(n: String) -> Texture2D:
	if n == "back" and Localization.is_rtl():
		n = "forward"
	return load("res://ui/icons/%s.svg" % n)


static func plate(color := PLATE, skew := 0.0, radius := 6, border := Color.TRANSPARENT, bw := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.skew = Vector2(skew, 0)
	s.set_corner_radius_all(radius)
	s.border_color = border
	s.set_border_width_all(bw)
	s.content_margin_left = 16
	s.content_margin_right = 16
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	s.anti_aliasing_size = 1.2
	return s


## Panel with cut corners, the standard surface for groups of controls.
static func panel(accent := Color.TRANSPARENT, border := Color(1, 1, 1, 0.09), cut := 16.0, margins := Vector2(20, 14)) -> CutPlate:
	return CutPlate.make(Color(0.105, 0.120, 0.150, 0.90), Color(0.050, 0.058, 0.078, 0.93), border, cut, accent, margins)


static func theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font = font("semi")
	t.default_font_size = 22
	t.set_color("font_color", "Label", WHITE)
	var grab := _dot(26, GREEN)
	for c in ["grabber", "grabber_highlight"]:
		t.set_icon(c, "HSlider", grab)
	var track := plate(Color(1, 1, 1, 0.14), 0, 4)
	track.content_margin_top = 4
	track.content_margin_bottom = 4
	var fill := plate(GREEN_DIM, 0, 4)
	fill.content_margin_top = 4
	fill.content_margin_bottom = 4
	t.set_stylebox("slider", "HSlider", track)
	t.set_stylebox("grabber_area", "HSlider", fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", fill)
	var sb := plate(Color(1, 1, 1, 0.05), 0, 3)
	sb.content_margin_left = 3
	sb.content_margin_right = 3
	t.set_stylebox("scroll", "VScrollBar", sb)
	var gr := plate(GREEN_DIM, 0, 3)
	gr.content_margin_left = 3
	gr.content_margin_right = 3
	for g in ["grabber", "grabber_highlight", "grabber_pressed"]:
		t.set_stylebox(g, "VScrollBar", gr)
	t.set_stylebox("normal", "LineEdit", plate(Color(1, 1, 1, 0.08), 0, 5))
	t.set_stylebox("focus", "LineEdit", plate(Color(1, 1, 1, 0.08), 0, 5, GREEN, 2))
	_theme = t
	return t


static func _dot(size: int, c: Color) -> ImageTexture:
	var im := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var r := size * 0.5
	for y in size:
		for x in size:
			var d := Vector2(x + 0.5 - r, y + 0.5 - r).length()
			im.set_pixel(x, y, Color(c, clampf(r - 1.0 - d, 0, 1)))
	return ImageTexture.create_from_image(im)


static func label(text: String, size := 22, color := WHITE, black := false, kind := "semi") -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font("black" if black else kind))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func bar(color: Color, height := 10) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.custom_minimum_size.y = height
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for p in [["background", Color(1, 1, 1, 0.13)], ["fill", color]]:
		var s := plate(p[1], 0.3, 2)
		s.set_content_margin_all(0)
		b.add_theme_stylebox_override(p[0], s)
	return b


static func texture(tex: Texture2D, size: float, color := WHITE) -> TextureRect:
	var r := TextureRect.new()
	r.texture = tex
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(size, size)
	r.self_modulate = color
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## Slanted button with icon, press feedback and tap sound. `primary` is the filled green variant.
static func button(text: String, icon_name := "", primary := false, size := 26, min_size := Vector2(0, 58)) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = min_size
	b.add_theme_font_override("font", font("black" if primary else "bold"))
	b.add_theme_font_size_override("font_size", size)
	var fg := INK if primary else WHITE
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, fg)
	for c in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_hover_pressed_color"]:
		b.add_theme_color_override(c, fg if primary else GREEN)
	b.add_theme_color_override("font_disabled_color", Color(WHITE, 0.4))
	b.add_theme_color_override("icon_disabled_color", Color(WHITE, 0.35))
	var m := Vector2(22, 8)
	var n := CutPlate.make(Color("6bff93"), Color("20e05a"), Color(1, 1, 1, 0.55), 16, Color.TRANSPARENT, m) if primary else CutPlate.make(Color(0.130, 0.150, 0.185, 0.90), Color(0.062, 0.072, 0.095, 0.92), Color(1, 1, 1, 0.13), 12, Color(GREEN, 0.85), m)
	var p := CutPlate.make(WHITE, Color("b9ffcb"), GREEN, 16, Color.TRANSPARENT, m) if primary else CutPlate.make(Color(0.16, 0.30, 0.22, 0.95), Color(0.08, 0.17, 0.12, 0.95), GREEN, 12, GREEN, m)
	for st in ["normal", "hover", "focus"]:
		b.add_theme_stylebox_override(st, n)
	b.add_theme_stylebox_override("pressed", p)
	b.add_theme_stylebox_override("hover_pressed", p)
	b.add_theme_stylebox_override("disabled", CutPlate.make(Color(0.09, 0.10, 0.12, 0.7), Color(0.05, 0.06, 0.07, 0.7), Color(1, 1, 1, 0.06), 12, Color.TRANSPARENT, m))
	if primary:
		b.add_child(Shine.new())
	if icon_name != "":
		b.icon = icon(icon_name)
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", int(size * 1.25))
		b.add_theme_constant_override("h_separation", 14)
	feedback(b)
	return b


static func feedback(b: BaseButton) -> void:
	b.button_down.connect(func() -> void:
		b.pivot_offset = b.size * 0.5
		var tw := b.create_tween()
		tw.tween_property(b, "scale", Vector2.ONE * 0.95, 0.06))
	b.button_up.connect(func() -> void:
		var tw := b.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(b, "scale", Vector2.ONE, 0.2))
	b.pressed.connect(func() -> void:
		Sfx.play("ui_tap", -4)
		Settings.vibrate(12))


## Bar whose value glides instead of jumping.
static func glide(b: ProgressBar, value: float, seconds := 0.5) -> void:
	b.step = 0.0
	b.create_tween().tween_property(b, "value", value, seconds).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


static func tag(text: String, color := GREEN) -> PanelContainer:
	var p := PanelContainer.new()
	var s := plate(Color(color, 0.16), 0.16, 3)
	s.content_margin_top = 1
	s.content_margin_bottom = 2
	s.content_margin_left = 10
	s.content_margin_right = 10
	p.add_theme_stylebox_override("panel", s)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.add_child(label(text, 17, color, false, "bold"))
	return p


## Keeps `c` inside the display cut-out safe area.
static func fit_safe_area(c: Control, pad := 22.0) -> void:
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var win := Vector2(DisplayServer.window_get_size())
	var m := Vector4(pad, pad * 0.7, pad, pad * 0.7)
	if OS.has_feature("mobile") and win.x > 0:
		var safe := Rect2(DisplayServer.get_display_safe_area())
		var k: Vector2 = c.get_viewport_rect().size / win
		m.x = maxf(m.x, safe.position.x * k.x + 8.0)
		m.y = maxf(m.y, safe.position.y * k.y)
		m.z = maxf(m.z, (win.x - safe.end.x) * k.x + 8.0)
		m.w = maxf(m.w, (win.y - safe.end.y) * k.y)
	c.offset_left = m.x
	c.offset_top = m.y
	c.offset_right = -m.z
	c.offset_bottom = -m.w


static func pop_in(c: Control, from := Vector2(0, 30), delay := 0.0) -> void:
	c.modulate.a = 0.0
	if not c.is_inside_tree():
		await c.tree_entered
	# containers settle their size first; moving them earlier would break their growth direction
	for i in 2:
		await c.get_tree().process_frame
		if not is_instance_valid(c) or not c.is_inside_tree():
			return
	var tw := c.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "modulate:a", 1.0, 0.28).set_delay(delay)
	if not c.get_parent() is Container:
		var p := c.position
		c.position = p + from
		tw.tween_property(c, "position", p, 0.38).set_delay(delay)
