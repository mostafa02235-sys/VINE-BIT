class_name SettingsPanel
extends ColorRect
## Full settings screen; used from the lobby and the pause menu. Every change applies at once.

signal closed

const ROWS := [
	["Graphics", ""],
	["Graphics quality", "quality", "choice", ["Low", "Medium", "High", "Ultra"], [0, 1, 2, 3]],
	["FPS limit", "fps_limit", "choice", ["30", "60", "90", "120"], [30, 60, 90, 120]],
	["Shadows", "shadows", "choice", ["Off", "Low", "High"], [0, 1, 2]],
	["Anti-aliasing", "aa", "choice", ["Off", "FXAA", "MSAA 2x", "MSAA 4x"], [0, 1, 2, 3]],
	["Render resolution", "render_scale", "slider", 0.5, 1.0, 0.05, "%d%%", 100.0],
	["Show FPS counter", "show_fps", "toggle"],
	["Camera and aim", ""],
	["Camera sensitivity", "cam_sens", "slider", 0.2, 3.0, 0.05, "%.2f", 1.0],
	["Aim sensitivity (while firing)", "aim_sens", "slider", 0.2, 3.0, 0.05, "%.2f", 1.0],
	["Camera shake", "camera_shake", "toggle"],
	["Field of view", "fov", "slider", 60.0, 100.0, 1.0, "%d°", 1.0],
	["Controls and sound", ""],
	["Touch button size", "button_scale", "slider", 0.7, 1.35, 0.05, "%d%%", 100.0],
	["Touch button opacity", "button_opacity", "slider", 0.2, 1.0, 0.05, "%d%%", 100.0],
	["Edit button layout", "layout", "layout"],
	["Vibration", "vibration", "toggle"],
	["Sound effects volume", "sfx_volume", "slider", 0.0, 1.0, 0.05, "%d%%", 100.0],
]

var _list: VBoxContainer
var _refreshers := {}


func _ready() -> void:
	theme = UIKit.theme()
	color = Color(0.012, 0.03, 0.026, 0.97)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var safe := VBoxContainer.new()
	safe.add_theme_constant_override("separation", 12)
	add_child(safe)
	UIKit.fit_safe_area(safe, 40)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 18)
	safe.add_child(head)
	var title := UIKit.label("SETTINGS", 48, UIKit.WHITE, true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var reset := UIKit.button("Reset to defaults", "", false, 22)
	reset.pressed.connect(func() -> void:
		Settings.reset())
	head.add_child(reset)
	var close := UIKit.button("Done", "", true, 26, Vector2(150, 58))
	close.name = "Done"
	close.pressed.connect(func() -> void:
		closed.emit()
		queue_free())
	head.add_child(close)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	safe.add_child(sc)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 8)
	sc.add_child(_list)
	for r: Array in ROWS:
		if r[1] == "":
			var h := UIKit.label(r[0], 26, UIKit.GREEN, false, "bold")
			h.custom_minimum_size.y = 46
			h.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
			_list.add_child(h)
		else:
			_add_row(r)
	Settings.changed.connect(_refresh)


func _add_row(r: Array) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UIKit.plate(Color(1, 1, 1, 0.045), 0, 6))
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	_list.add_child(p)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	row.custom_minimum_size.y = 50
	row.add_theme_constant_override("separation", 14)
	p.add_child(row)
	var l := UIKit.label(r[0], 24)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(l)
	var key: String = r[1]
	match r[2]:
		"choice":
			var btns: Array[Button] = []
			for i in r[3].size():
				var b := _seg(r[3][i])
				b.pressed.connect(func() -> void: Settings.set_value(key, r[4][i]))
				row.add_child(b)
				btns.append(b)
			_refreshers[key] = func() -> void:
				for i in btns.size():
					_mark(btns[i], Settings.get_value(key) == r[4][i])
		"toggle":
			var b := _seg("On")
			b.custom_minimum_size.x = 110
			b.pressed.connect(func() -> void: Settings.set_value(key, not Settings.get_value(key)))
			row.add_child(b)
			_refreshers[key] = func() -> void:
				var on: bool = Settings.get_value(key)
				b.text = "On" if on else "Off"
				_mark(b, on)
		"layout":
			var b := _seg("Open editor")
			b.name = "OpenLayoutEditor"
			b.custom_minimum_size.x = 190
			b.pressed.connect(func() -> void: get_parent().add_child(LayoutEditor.new()))
			row.add_child(b)
			_refreshers[key] = func() -> void: _mark(b, false)
		"slider":
			var s := HSlider.new()
			s.min_value = r[3]
			s.max_value = r[4]
			s.step = r[5]
			s.custom_minimum_size = Vector2(430, 44)
			s.focus_mode = Control.FOCUS_NONE
			row.add_child(s)
			var v := UIKit.label("", 24, UIKit.GREEN, false, "bold")
			v.custom_minimum_size.x = 74
			v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			v.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			row.add_child(v)
			s.value_changed.connect(func(x: float) -> void: Settings.set_value(key, x))
			_refreshers[key] = func() -> void:
				var x: float = Settings.get_value(key)
				s.set_value_no_signal(x)
				v.text = r[6] % (x * r[7] if r[6].contains(".") else roundi(x * r[7]))
	_refreshers[key].call()


func _seg(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(96, 46)
	b.add_theme_font_override("font", UIKit.font("bold"))
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	UIKit.feedback(b)
	return b


func _mark(b: Button, on: bool) -> void:
	var s := UIKit.plate(UIKit.GREEN if on else Color(1, 1, 1, 0.08), 0.16, 4)
	for k in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(k, s)
	for k in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(k, UIKit.INK if on else UIKit.WHITE)


func _refresh(key: String) -> void:
	if _refreshers.has(key):
		_refreshers[key].call()
