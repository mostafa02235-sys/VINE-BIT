class_name Segmented
extends HBoxContainer
## Row of mutually exclusive choices, used by the settings and training menus.

signal picked(index: int)

var buttons: Array[Button] = []


func setup(names: Array, min_width := 84.0, height := 46.0) -> Segmented:
	add_theme_constant_override("separation", 6)
	mouse_filter = Control.MOUSE_FILTER_PASS
	for i in names.size():
		var b := Button.new()
		b.text = names[i]
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(min_width, height)
		b.add_theme_font_override("font", UIKit.font("bold"))
		b.add_theme_font_size_override("font_size", 21)
		b.mouse_filter = Control.MOUSE_FILTER_PASS
		UIKit.feedback(b)
		b.pressed.connect(func() -> void: picked.emit(i))
		add_child(b)
		buttons.append(b)
	return self


func mark(index: int) -> void:
	for i in buttons.size():
		var on := i == index
		var s := CutPlate.make(UIKit.GREEN if on else Color(1, 1, 1, 0.09), UIKit.GREEN.darkened(0.12) if on else Color(1, 1, 1, 0.05), Color.TRANSPARENT, 9, Color.TRANSPARENT, Vector2(12, 4))
		for k in ["normal", "hover", "pressed", "focus"]:
			buttons[i].add_theme_stylebox_override(k, s)
		buttons[i].add_theme_stylebox_override("disabled", CutPlate.make(Color(1, 1, 1, 0.03), Color(1, 1, 1, 0.02), Color.TRANSPARENT, 9, Color.TRANSPARENT, Vector2(12, 4)))
		for k in ["font_color", "font_hover_color", "font_pressed_color"]:
			buttons[i].add_theme_color_override(k, UIKit.INK if on else UIKit.WHITE)
		buttons[i].add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.28))
