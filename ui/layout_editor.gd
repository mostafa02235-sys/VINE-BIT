class_name LayoutEditor
extends ColorRect
## Lets the player drag every control, resize it and set the opacity. Saved locally on Done.

var _icons := {}
var changes := {}
var selected := "attack"
var _safe := Rect2()
var _drag := -1
var _size: HSlider
var _name: Label

const TITLES := {"attack": "Attack", "jump": "Jump", "crouch": "Crouch", "recharge": "Recharge", "view": "Camera", "ability_0": "Ability 1", "ability_1": "Ability 2", "ability_2": "Ultimate", "sprint": "Sprint", "command": "Commands", "joystick": "Move stick"}


func _ready() -> void:
	theme = UIKit.theme()
	color = Color(0.028, 0.034, 0.048, 0.97)
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	changes = (Settings.get_value("layout") as Dictionary).duplicate(true)
	_safe = ControlLayout.safe_rect(self)
	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", UIKit.panel(UIKit.GREEN))
	bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bar.offset_top = 14
	add_child(bar)
	var v := VBoxContainer.new()
	bar.add_child(v)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	v.add_child(row)
	_name = UIKit.label("", 26, UIKit.GREEN, false, "bold")
	_name.custom_minimum_size.x = 130
	row.add_child(_name)
	_size = _slider(row, "Size", 0.6, 1.7, func(x: float) -> void:
		var c: Array = changes.get(selected, [0.0, 0.0, 1.0])
		changes[selected] = [c[0], c[1], x]
		_clamp(selected)
		queue_redraw())
	var op := _slider(row, "Opacity", 0.2, 1.0, func(x: float) -> void:
		Settings.set_value("button_opacity", x)
		queue_redraw())
	op.set_value_no_signal(Settings.get_value("button_opacity"))
	var reset := UIKit.button("Reset", "", false, 22, Vector2(110, 52))
	reset.name = "ResetLayout"
	reset.pressed.connect(func() -> void:
		changes.clear()
		_select(selected)
		queue_redraw())
	row.add_child(reset)
	var done := UIKit.button("Save", "", true, 24, Vector2(120, 52))
	done.name = "SaveLayout"
	done.pressed.connect(func() -> void:
		Settings.set_value("layout", changes.duplicate(true))
		queue_free())
	row.add_child(done)
	v.add_child(UIKit.label("Drag a button to move it. Tap one to resize it.", 19, UIKit.MUTED))
	_select("attack")


func _slider(row: Control, text: String, a: float, b: float, f: Callable) -> HSlider:
	row.add_child(UIKit.label(text, 22))
	var s := HSlider.new()
	s.min_value = a
	s.max_value = b
	s.step = 0.05
	s.custom_minimum_size = Vector2(170, 44)
	s.focus_mode = Control.FOCUS_NONE
	s.value_changed.connect(f)
	row.add_child(s)
	return s


func _select(id: String) -> void:
	selected = id
	_name.text = TITLES[id]
	_size.set_value_no_signal(changes.get(id, [0, 0, 1.0])[2])
	queue_redraw()


func place(id: String) -> Vector2:
	return ControlLayout.position_of(id, _safe, changes)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		if e.pressed and _drag < 0:
			var best := ""
			var best_d := INF
			for id: String in ControlLayout.BUTTONS:
				var d := place(id).distance_to(e.position) / ControlLayout.radius_of(id, changes)
				if d < 1.15 and d < best_d:
					best = id
					best_d = d
			if best != "":
				_drag = e.index
				_select(best)
		elif not e.pressed and e.index == _drag:
			_drag = -1
	elif e is InputEventScreenDrag and e.index == _drag:
		var c: Array = changes.get(selected, [0.0, 0.0, 1.0])
		changes[selected] = [c[0] + e.relative.x, c[1] + e.relative.y, c[2]]
		_clamp(selected)
		queue_redraw()


## Keeps a control fully on screen.
func _clamp(id: String) -> void:
	var r := ControlLayout.radius_of(id, changes)
	var p := place(id)
	var q := p.clamp(Vector2(r, r), size - Vector2(r, r))
	var c: Array = changes.get(id, [0.0, 0.0, 1.0])
	changes[id] = [c[0] + q.x - p.x, c[1] + q.y - p.y, c[2]]


func _draw() -> void:
	var op: float = Settings.get_value("button_opacity")
	var hero := HeroRegistry.hero(GameState.hero_id)
	if _icons.is_empty(): # kept for the editor's lifetime: a texture freed after _draw shows as a white square
		_icons = {"attack": hero.primary.icon, "ability_0": hero.abilities[0].icon, "ability_1": hero.abilities[1].icon, "ability_2": hero.abilities[2].icon, "view": UIKit.icon("camera")}
		for id: String in ControlLayout.BUTTONS:
			if id != "joystick" and not _icons.has(id):
				_icons[id] = UIKit.icon("chat" if id == "command" else id)
	for id: String in ControlLayout.BUTTONS:
		var p := place(id)
		var r := ControlLayout.radius_of(id, changes)
		var on := id == selected
		draw_circle(p, r, Color(hero.accent.darkened(0.6) if id in ["attack", "ability_2"] else Color(0.08, 0.16, 0.13), 0.9 * op))
		draw_arc(p, r, 0, TAU, 56, Color(UIKit.GREEN if on else UIKit.WHITE, 1.0 if on else 0.6 * op), 5.0 if on else 2.5, true)
		if id == "joystick":
			draw_circle(p, r * 0.39, Color(UIKit.WHITE, 0.6 * op))
		else:
			var s := r * 1.0
			draw_texture_rect(_icons[id], Rect2(p - Vector2(s, s) * 0.5, Vector2(s, s)), false, Color(1, 1, 1, op))
