class_name MatchUi
## Small parts shared by the match screens.

static func portrait(hero_id: String, px: float, color := Color.TRANSPARENT) -> Control:
	var h := HeroRegistry.hero(hero_id)
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(px, px)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.clip_contents = true
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var s := UIKit.plate(h.accent.darkened(0.68), 0, 5, color if color.a > 0.0 else h.accent, 2)
	s.set_content_margin_all(2)
	p.add_theme_stylebox_override("panel", s)
	var t := TextureRect.new()
	t.texture = h.portrait
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(t)
	return p


## Player name with the small BOT badge. Names are never translated.
static func name_tag(text: String, bot: bool, px := 22, color := UIKit.WHITE) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_theme_constant_override("separation", 7)
	var l := UIKit.label(text, px, color, false, "bold")
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	r.add_child(l)
	if bot:
		r.add_child(bot_badge(maxi(12, int(px * 0.62))))
	return r


static func bot_badge(px := 13) -> PanelContainer:
	var p := PanelContainer.new()
	var s := UIKit.plate(Color(0.10, 0.12, 0.16, 0.85), 0, 3)
	s.content_margin_left = 5
	s.content_margin_right = 5
	s.content_margin_top = 0
	s.content_margin_bottom = 0
	p.add_theme_stylebox_override("panel", s)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(UIKit.label("BOT", px, UIKit.MUTED, false, "bold"))
	return p


static func outline(l: Label, px := 7) -> Label:
	l.add_theme_constant_override("outline_size", px)
	l.add_theme_color_override("font_outline_color", Color(0, 0.05, 0.03, 0.8))
	return l


static func clock(seconds: float) -> String:
	var s := ceili(seconds)
	return "%d:%02d" % [s / 60, s % 60]


static func screen(color := Color(0.028, 0.034, 0.048, 0.97)) -> ColorRect:
	var r := ColorRect.new()
	r.color = color
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_STOP
	return r
