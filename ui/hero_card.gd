class_name HeroCard
extends Button
## Portrait card used by the hero menu and the training menu.

var hero: HeroData
var _name: Label
var _role: Label


func setup(h: HeroData, selected: bool, height := 150.0) -> void:
	hero = h
	custom_minimum_size = Vector2(118, height)
	focus_mode = Control.FOCUS_NONE
	clip_contents = true
	var p := TextureRect.new()
	p.texture = h.portrait
	p.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	p.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(p)
	p.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 4)
	var shade := ColorRect.new()
	shade.color = Color(0, 0.02, 0.015, 0.72)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	shade.offset_top = -36
	shade.offset_left = 4
	shade.offset_right = -4
	shade.offset_bottom = -4
	_name = UIKit.label(h.display_name, 24, UIKit.WHITE, true)
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	shade.add_child(_name)
	_name.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mark(selected)
	UIKit.feedback(self)


func mark(on: bool) -> void:
	for s in ["normal", "hover", "pressed", "focus"]:
		add_theme_stylebox_override(s, UIKit.plate(hero.accent.darkened(0.65), 0, 8, hero.accent if on else Color(1, 1, 1, 0.16), 4 if on else 2))
	create_tween().tween_property(self, "modulate", Color.WHITE if on else Color(0.72, 0.76, 0.74), 0.15)
