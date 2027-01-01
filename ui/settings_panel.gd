class_name SettingsPanel
extends Control
## Settings screen for the lobby and the pause menu. Every change applies at once; the part of the
## screen that is not covered keeps showing the live scene as a preview.

signal closed

const Q3 := ["Off", "Low", "High"]
const Q4 := ["Low", "Medium", "High", "Ultra"]
const PAGES := [
	["Graphics", [
		["Graphics quality", "quality", "choice", ["Low", "Medium", "High", "Ultra", "Custom"], [0, 1, 2, 3, 4]],
		["FPS limit", "fps_limit", "fps", ["30", "45", "60", "90", "120", "Max"], [30, 45, 60, 90, 120, 0]],
		["Render resolution", "render_scale", "slider", 0.5, 1.0, 0.05, "%d%%", 100.0],
		["Dynamic resolution", "dynamic_resolution", "toggle"],
		["Shadows", "shadows", "choice", ["Off", "Low", "Medium", "High"], [0, 1, 2, 3]],
		["Anti-aliasing", "aa", "choice", ["Off", "FXAA", "MSAA 2x", "MSAA 4x"], [0, 1, 2, 3]],
		["Bloom", "bloom", "toggle"],
		["Show FPS counter", "show_fps", "toggle"],
		["Performance overlay", "perf_overlay", "toggle"],
	]],
	["Details", [
		["Texture quality", "textures", "choice", ["Low", "Medium", "High"], [0, 1, 2]],
		["Character detail", "characters", "choice", Q4, [0, 1, 2, 3]],
		["Particles", "particles", "choice", Q4, [0, 1, 2, 3]],
		["Vegetation", "vegetation", "choice", ["Off", "Low", "High", "Ultra"], [0, 1, 2, 3]],
		["Water", "water", "choice", ["Low", "Medium", "High"], [0, 1, 2]],
		["Reflections", "reflections", "choice", Q3, [0, 1, 2]],
		["View distance", "view_distance", "choice", ["Near", "Medium", "Far", "Very far"], [0, 1, 2, 3]],
		["Animation quality", "animation_quality", "choice", ["Simple", "Full"], [0, 1]],
		["Hair and cloth movement", "secondary_motion", "toggle"],
		["Time of day", "time_of_day", "choice", ["Sunrise", "Day", "Sunset", "Night"], [0, 1, 2, 3]],
	]],
	["Camera", [
		["Camera sensitivity", "cam_sens", "slider", 0.2, 3.0, 0.05, "%.2f", 1.0],
		["Aim sensitivity (while firing)", "aim_sens", "slider", 0.2, 3.0, 0.05, "%.2f", 1.0],
		["Camera distance", "camera_distance", "slider", 0.8, 1.4, 0.05, "%d%%", 100.0],
		["Shoulder", "left_shoulder", "choice", ["Right", "Left"], [false, true]],
		["Field of view", "fov", "slider", 60.0, 100.0, 1.0, "%d°", 1.0],
		["First person field of view", "fp_fov", "slider", 60.0, 100.0, 1.0, "%d°", 1.0],
	]],
	["Controls", [
		["Touch button size", "button_scale", "slider", 0.7, 1.35, 0.05, "%d%%", 100.0],
		["Touch button opacity", "button_opacity", "slider", 0.2, 1.0, 0.05, "%d%%", 100.0],
		["Edit button layout", "layout", "layout"],
		["Vibration", "vibration", "toggle"],
		["Sound effects volume", "sfx_volume", "slider", 0.0, 1.0, 0.05, "%d%%", 100.0],
		["Bot debug overlay", "ai_debug", "toggle"],
	]],
	["Comfort", [
		["Reduced effects", "reduced_effects", "toggle"],
		["Reduced flashes", "reduced_flash", "toggle"],
		["Camera shake", "camera_shake", "toggle"],
		["Camera movement", "camera_motion", "slider", 0.0, 1.0, 0.1, "%d%%", 100.0],
		["Ultimate camera", "cinematic_ultimate", "toggle"],
	]],
	["Language", [
		["Language", "language", "choice", ["Automatic", "English", "العربية"], ["", "en", "ar"]],
	]],
]

static var last_page := 0
var _list: VBoxContainer
var _tabs: Array[Button] = []
var _refreshers := {}
var _scroll: ScrollContainer


func _ready() -> void:
	theme = UIKit.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0.028, 0.034, 0.046, 0.95)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.anchor_right = 0.80
	add_child(bg)
	var edge := ColorRect.new()
	edge.color = UIKit.GREEN
	edge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	edge.anchor_left = 0.80
	edge.anchor_right = 0.80
	edge.offset_right = 4
	add_child(edge)
	var safe := Control.new()
	safe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(safe)
	UIKit.fit_safe_area(safe, 30)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	safe.add_child(v)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.anchor_right = 0.80
	v.offset_right = -18
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 18)
	v.add_child(head)
	var title := UIKit.label("SETTINGS", 46, UIKit.WHITE, true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var reset := UIKit.button("Reset to defaults", "", false, 21, Vector2(0, 54))
	reset.pressed.connect(func() -> void: Settings.reset())
	head.add_child(reset)
	var close := UIKit.button("Done", "", true, 26, Vector2(150, 54))
	close.name = "Done"
	close.pressed.connect(func() -> void:
		closed.emit()
		queue_free())
	head.add_child(close)
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 18)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(body)
	var side := VBoxContainer.new()
	side.add_theme_constant_override("separation", 8)
	side.custom_minimum_size.x = 196
	body.add_child(side)
	for i in PAGES.size():
		var b := UIKit.button(PAGES[i][0], "", false, 24, Vector2(196, 56))
		b.name = "Page_" + String(PAGES[i][0])
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(show_page.bind(i))
		side.add_child(b)
		_tabs.append(b)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 7)
	_scroll.add_child(_list)
	Settings.changed.connect(_refresh)
	show_page(last_page)


func show_page(i: int) -> void:
	last_page = i
	_refreshers.clear()
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	for t in _tabs.size():
		for k in ["font_color", "font_hover_color", "font_pressed_color"]:
			_tabs[t].add_theme_color_override(k, UIKit.GREEN if t == i else UIKit.MUTED)
	for r: Array in PAGES[i][1]:
		_add_row(r)
	if PAGES[i][0] == "Graphics" and Settings.max_refresh() < 120:
		_list.add_child(UIKit.label("Greyed out rates are higher than this screen supports.", 19, UIKit.MUTED))
	_scroll.scroll_vertical = 0
	_list.modulate.a = 0.0
	create_tween().tween_property(_list, "modulate:a", 1.0, 0.18)


func _add_row(r: Array) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", CutPlate.make(Color(1, 1, 1, 0.055), Color(1, 1, 1, 0.03), Color.TRANSPARENT, 10, Color.TRANSPARENT, Vector2(16, 5)))
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	_list.add_child(p)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	row.custom_minimum_size.y = 48
	row.add_theme_constant_override("separation", 14)
	p.add_child(row)
	var l := UIKit.label(r[0], 23)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(l)
	var key: String = r[1]
	match r[2]:
		"choice", "fps":
			var seg := Segmented.new().setup(r[3], 76.0 if r[3].size() > 4 else 92.0, 44)
			seg.picked.connect(func(i: int) -> void: Settings.set_value(key, r[4][i]))
			row.add_child(seg)
			if r[2] == "fps":
				for i in r[4].size():
					seg.buttons[i].disabled = not Settings.fps_supported(r[4][i])
			_refreshers[key] = func() -> void: seg.mark(r[4].find(Settings.get_value(key)))
		"toggle":
			var seg := Segmented.new().setup(["Off", "On"], 76, 44)
			seg.picked.connect(func(i: int) -> void: Settings.set_value(key, i == 1))
			row.add_child(seg)
			_refreshers[key] = func() -> void: seg.mark(1 if Settings.get_value(key) else 0)
		"layout":
			var b := UIKit.button("Open editor", "", false, 21, Vector2(190, 44))
			b.name = "OpenLayoutEditor"
			b.pressed.connect(func() -> void: get_parent().add_child(LayoutEditor.new()))
			row.add_child(b)
			_refreshers[key] = func() -> void: pass
		"slider":
			var s := HSlider.new()
			s.min_value = r[3]
			s.max_value = r[4]
			s.step = r[5]
			s.custom_minimum_size = Vector2(340, 44)
			s.focus_mode = Control.FOCUS_NONE
			row.add_child(s)
			var v := UIKit.label("", 23, UIKit.GREEN, false, "bold")
			v.custom_minimum_size.x = 70
			v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			v.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			row.add_child(v)
			s.value_changed.connect(func(x: float) -> void: Settings.set_value(key, x))
			_refreshers[key] = func() -> void:
				var x: float = Settings.get_value(key)
				s.set_value_no_signal(x)
				v.text = r[6] % (x * r[7] if r[6].contains(".") else roundi(x * r[7]))
	_refreshers[key].call()


func _refresh(key: String) -> void:
	if _refreshers.has(key):
		_refreshers[key].call()
