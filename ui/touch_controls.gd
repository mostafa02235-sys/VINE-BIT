class_name TouchControls
extends Control
## Multi-touch controls. Every finger is tracked by index, so moving, aiming, jumping and
## attacking at the same time all work. Buttons are drawn here to keep one draw pass.

signal pause_pressed

const LOOK_BASE := 0.0042 ## radians per UI unit at sensitivity 1
const JOY_RADIUS := 88.0

class Btn:
	var id := ""
	var anchor := Vector2.ONE ## corner of the safe area this offset is measured from
	var offset := Vector2.ZERO
	var radius := 40.0
	var icon: Texture2D
	var tint := Color.WHITE
	var pos := Vector2.ZERO
	var finger := -1
	var pulse := 0.0
	var locked := false
	var cooldown := 0.0 ## 0..1 remaining

var player: Player
var enabled := true
var _btns: Array[Btn] = []
var _by_id := {}
var _joy_finger := -1
var _joy_origin := Vector2.ZERO
var _joy := Vector2.ZERO
var _look_finger := -1
var _sprint_lock := false
var _crouch := false
var _safe := Rect2()
var _k := 1.0


func setup(p: Player) -> void:
	player = p
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := p.hero
	_add("attack", Vector2.ONE, Vector2(-172, -160), 68, h.primary.icon, UIKit.EMBER)
	_add("jump", Vector2.ONE, Vector2(-62, -84), 45, UIKit.icon("jump"))
	_add("crouch", Vector2.ONE, Vector2(-56, -196), 40, UIKit.icon("crouch"))
	_add("recharge", Vector2.ONE, Vector2(-296, -76), 39, UIKit.icon("recharge"))
	_add("view", Vector2.ONE, Vector2(-50, -298), 35, UIKit.icon("camera"))
	for i in h.abilities.size():
		var a := h.abilities[i]
		var b := _add("ability_%d" % i, Vector2.ONE, [Vector2(-166, -290), Vector2(-296, -196), Vector2(-296, -322)][i], 50.0 if a.is_ultimate else 42.0, a.icon, UIKit.GOLD if a.is_ultimate else UIKit.GREEN)
		b.locked = a.locked
	_add("sprint", Vector2(0, 1), Vector2(340, -88), 41, UIKit.icon("sprint"))
	_add("pause", Vector2(1, 0), Vector2(-32, 34), 30, UIKit.icon("pause"))
	Settings.changed.connect(func(_key: String) -> void: _layout())
	resized.connect(_layout)
	_layout()


func _add(id: String, anchor: Vector2, offset: Vector2, radius: float, tex: Texture2D, tint := UIKit.WHITE) -> Btn:
	var b := Btn.new()
	b.id = id
	b.anchor = anchor
	b.offset = offset
	b.radius = radius
	b.icon = tex
	b.tint = tint
	_btns.append(b)
	_by_id[id] = b
	return b


func _layout() -> void:
	if not is_inside_tree():
		return
	var probe := Control.new()
	add_child(probe)
	UIKit.fit_safe_area(probe, 18)
	_safe = Rect2(Vector2(probe.offset_left, probe.offset_top), size + Vector2(probe.offset_right - probe.offset_left, probe.offset_bottom - probe.offset_top))
	probe.queue_free()
	_k = Settings.get_value("button_scale")
	for b in _btns:
		var s := 1.0 if b.id == "pause" else _k
		b.pos = _safe.position + _safe.size * b.anchor + b.offset * s
	queue_redraw()


func radius_of(b: Btn) -> float:
	return b.radius * (1.0 if b.id == "pause" else _k)


func button_position(id: String) -> Vector2:
	return _by_id[id].pos


func joystick_home() -> Vector2:
	return _safe.position + Vector2(0, _safe.size.y) + Vector2(178, -168) * _k


func release_all() -> void:
	for b in _btns:
		b.finger = -1
	_joy_finger = -1
	_joy = Vector2.ZERO
	_look_finger = -1
	_sprint_lock = false
	_crouch = false
	player.input.clear()
	player.input.crouch = false


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and player:
		release_all()


func _unhandled_input(event: InputEvent) -> void:
	if not enabled or player == null:
		return
	if event is InputEventScreenTouch:
		var p: Vector2 = event.position
		if event.pressed:
			_touch_down(event.index, p)
		else:
			_touch_up(event.index)
	elif event is InputEventScreenDrag:
		_touch_move(event.index, event.position, event.relative)
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_SPACE: player.input.press_jump()
			KEY_C: _toggle_crouch()
			KEY_R: player.input.press_recharge()
			KEY_V: player.input.press_view()
			KEY_Q: player.input.press_ability(0)
			KEY_E: player.input.press_ability(1)
			KEY_X: player.input.press_ability(2)
			KEY_ESCAPE: pause_pressed.emit()


func _touch_down(i: int, p: Vector2) -> void:
	var best: Btn = null
	var best_d := INF
	for b in _btns:
		var d := b.pos.distance_to(p) / (radius_of(b) * 1.14)
		if d < 1.0 and d < best_d and b.finger < 0:
			best = b
			best_d = d
	if best:
		best.finger = i
		best.pulse = 1.0
		_press(best)
	elif p.x < size.x * 0.42 and p.y > size.y * 0.22:
		if _joy_finger < 0:
			_joy_finger = i
			_joy_origin = p
			_joy = Vector2.ZERO
	elif _look_finger < 0:
		_look_finger = i


func _touch_move(i: int, p: Vector2, rel: Vector2) -> void:
	if i == _joy_finger:
		var r := JOY_RADIUS * _k
		var v := p - _joy_origin
		if v.length() > r * 1.35:
			_joy_origin = p - v.normalized() * r * 1.35 # the stick follows the thumb
			v = p - _joy_origin
		_joy = (v / r).limit_length(1.35)
	elif i == _look_finger:
		_look(rel, Settings.get_value("cam_sens"))
	elif _by_id.attack.finger == i:
		_look(rel, Settings.get_value("aim_sens")) # drag on the attack button to aim while firing


func _touch_up(i: int) -> void:
	if i == _joy_finger:
		_joy_finger = -1
		_joy = Vector2.ZERO
		_sprint_lock = false
	if i == _look_finger:
		_look_finger = -1
	for b in _btns:
		if b.finger == i:
			b.finger = -1


func _look(rel: Vector2, sens: float) -> void:
	player.input.look += rel * LOOK_BASE * sens


func _toggle_crouch() -> void:
	_crouch = not _crouch


func _press(b: Btn) -> void:
	Settings.vibrate(10)
	match b.id:
		"jump":
			_crouch = false
			player.input.press_jump()
		"crouch": _toggle_crouch()
		"recharge": player.input.press_recharge()
		"view": player.input.press_view()
		"sprint": _sprint_lock = not _sprint_lock
		"pause": pause_pressed.emit()
		_:
			if b.id.begins_with("ability_"):
				var slot := int(b.id.trim_prefix("ability_"))
				if b.locked:
					Sfx.play("empty", -10)
				else:
					player.input.press_ability(slot)


func _process(delta: float) -> void:
	if player == null:
		return
	if enabled:
		var mv := _joy.limit_length(1.0)
		if mv.length() < 0.12:
			mv = Vector2.ZERO
		var kb := Vector2(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)), float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
		player.input.move = mv if kb == Vector2.ZERO else kb.normalized()
		player.input.sprint = _sprint_lock or _joy.length() > 1.25 or Input.is_physical_key_pressed(KEY_SHIFT)
		player.input.fire = _by_id.attack.finger >= 0 or Input.is_physical_key_pressed(KEY_F)
		player.input.crouch = _crouch
	for b in _btns:
		b.pulse = move_toward(b.pulse, 1.0 if b.finger >= 0 else 0.0, delta * 7.0)
	var ab := player.abilities.slots
	for i in ab.size():
		var d := ab[i].data
		_by_id["ability_%d" % i].cooldown = ab[i].cooldown_left / d.cooldown if d.cooldown > 0.0 else 0.0
	queue_redraw()


func _draw() -> void:
	if player == null:
		return
	var op: float = Settings.get_value("button_opacity")
	# joystick
	var r := JOY_RADIUS * _k
	var c := _joy_origin if _joy_finger >= 0 else joystick_home()
	draw_circle(c, r, Color(0.02, 0.05, 0.04, 0.34 * op))
	draw_arc(c, r, 0, TAU, 48, Color(UIKit.WHITE, 0.55 * op), 2.5, true)
	for i in 4:
		var a := i * PI / 2
		var d := Vector2(cos(a), sin(a))
		var q := Vector2(-d.y, d.x)
		draw_polyline([c + d * r * 0.72 + q * 7, c + d * r * 0.83, c + d * r * 0.72 - q * 7], Color(UIKit.WHITE, 0.5 * op), 2.5, true)
	var knob := c + _joy.limit_length(1.0) * r * 0.72
	draw_circle(knob, 34 * _k, Color(UIKit.GREEN if player.sprinting else UIKit.WHITE, (0.9 if _joy_finger >= 0 else 0.45) * op))
	for b in _btns:
		_draw_button(b, op)


func _draw_button(b: Btn, op: float) -> void:
	var r := radius_of(b) * (1.0 - 0.07 * b.pulse)
	var on := (b.id == "crouch" and player.crouching) or (b.id == "sprint" and (_sprint_lock or player.sprinting)) or (b.id == "view" and player.rig.first_person)
	var base := Color(0.02, 0.05, 0.045, 0.55 * op)
	if b.id == "attack":
		base = Color(0.42, 0.04, 0.03, 0.62 * op)
	if on:
		base = Color(UIKit.GREEN_DIM, 0.75 * op)
	base = base.lerp(Color(b.tint, 0.75 * op), b.pulse * 0.45)
	draw_circle(b.pos, r, base)
	var edge := Color(b.tint, (0.35 if b.locked else 0.9) * op)
	draw_arc(b.pos, r, 0, TAU, 56, edge, 3.0 if b.radius > 45 else 2.2, true)
	if b.id == "attack" and player.orbs:
		var f := player.orbs
		var frac := 1.0 - f.recharge_left / f.recharge_time if f.is_recharging() else float(f.ammo) / f.max_ammo
		draw_arc(b.pos, r + 7, -PI / 2, -PI / 2 + TAU * frac, 64, Color(UIKit.GREEN if f.is_recharging() else UIKit.GOLD, 0.95 * op), 5.0, true)
	if b.cooldown > 0.0:
		draw_arc(b.pos, r * 0.86, -PI / 2, -PI / 2 + TAU * b.cooldown, 48, Color(0, 0, 0, 0.6), r * 0.25)
	var s := r * (0.98 if b.radius > 60 else 1.06)
	draw_texture_rect(b.icon, Rect2(b.pos - Vector2(s, s) * 0.5, Vector2(s, s)), false, Color(1, 1, 1, (0.28 if b.locked else 0.95) * op))
	if b.locked:
		var ls := r * 0.36
		var lp := b.pos + Vector2(r, r) * 0.58
		var lc := Color(b.tint, op)
		draw_circle(lp, ls * 1.25, Color(0.02, 0.05, 0.04, 0.92 * op))
		draw_rect(Rect2(lp + Vector2(-0.55, -0.12) * ls, Vector2(1.1, 0.85) * ls), lc)
		draw_arc(lp + Vector2(0, -0.14) * ls, ls * 0.36, PI, TAU, 14, lc, ls * 0.2, true)
