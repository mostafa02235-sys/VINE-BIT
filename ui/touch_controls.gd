class_name TouchControls
extends Control
## Multi-touch controls. Every finger is tracked by index, so moving, aiming, jumping and
## attacking at the same time all work. Buttons are drawn here to keep one draw pass.

signal pause_pressed
signal training_pressed
signal scores_pressed
signal command_pressed

const LOOK_BASE := 0.0042 ## radians per UI unit at sensitivity 1

class Btn:
	var id := ""
	var radius := 40.0
	var icon: Texture2D
	var tint := Color.WHITE
	var pos := Vector2.ZERO
	var finger := -1
	var pulse := 0.0
	var ability: Ability

var player: Player
var enabled := true
var _btns: Array[Btn] = []
var _by_id := {}
var _joy_finger := -1
var _joy_origin := Vector2.ZERO
var _joy := Vector2.ZERO
var _joy_r := 88.0
var _look_finger := -1
var _match := false
var _sprint_lock := false
var _crouch := false
var _safe := Rect2()
var _t := 0.0


func setup(p: Player) -> void:
	player = p
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for id: String in ControlLayout.BUTTONS:
		if id != "joystick":
			_add(id)
	_add("pause").icon = UIKit.icon("pause")
	_add("training")
	_by_id.command.icon = UIKit.icon("chat")
	_by_id.command.tint = UIKit.GOLD
	for i: String in ["jump", "crouch", "sprint", "recharge"]:
		_by_id[i].icon = UIKit.icon(i)
	_by_id.view.icon = UIKit.icon("camera")
	_by_id.training.tint = UIKit.GOLD
	_by_id.training.icon = UIKit.icon("target")
	p.hero_changed.connect(func(_h: HeroData) -> void: bind_hero())
	bind_hero()
	Settings.changed.connect(func(_key: String) -> void: _layout())
	resized.connect(_layout)
	_layout()


## A match shows the scoreboard where training has its menu, and adds the command button.
func set_match(on: bool) -> void:
	_match = on
	_by_id.training.icon = UIKit.icon("score" if on else "target")
	queue_redraw()


func _add(id: String) -> Btn:
	var b := Btn.new()
	b.id = id
	_btns.append(b)
	_by_id[id] = b
	return b


## Points the ability buttons at the current hero.
func bind_hero() -> void:
	release_all()
	_by_id.attack.icon = player.hero.primary.icon
	_by_id.attack.tint = player.hero.accent
	_by_id.attack.ability = player.abilities.primary
	for i in 3:
		var b: Btn = _by_id["ability_%d" % i]
		b.ability = player.abilities.slots[i]
		b.icon = b.ability.data.icon
		b.tint = UIKit.GOLD if b.ability.data.is_ultimate else player.hero.accent.lightened(0.25)


func _layout() -> void:
	if not is_inside_tree():
		return
	_safe = ControlLayout.safe_rect(self)
	var changes: Dictionary = Settings.get_value("layout")
	for b in _btns:
		if b.id == "pause":
			b.pos = _safe.position + Vector2(_safe.size.x - 32, 34)
			b.radius = 30
		elif b.id == "training":
			b.pos = _safe.position + Vector2(_safe.size.x - 106, 34)
			b.radius = 30
		else:
			b.pos = ControlLayout.position_of(b.id, _safe, changes)
			b.radius = ControlLayout.radius_of(b.id, changes)
	_joy_r = ControlLayout.radius_of("joystick", changes)
	queue_redraw()


func button_position(id: String) -> Vector2:
	return _by_id[id].pos


func joystick_home() -> Vector2:
	return ControlLayout.position_of("joystick", _safe, Settings.get_value("layout"))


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
			KEY_T: (scores_pressed if _match else training_pressed).emit()
			KEY_G: command_pressed.emit()
			KEY_ESCAPE: pause_pressed.emit()


func _touch_down(i: int, p: Vector2) -> void:
	var best: Btn = null
	var best_d := INF
	for b in _btns:
		if b.id == "command" and not _match:
			continue
		var d := b.pos.distance_to(p) / (b.radius * 1.14)
		if d < 1.0 and d < best_d and b.finger < 0:
			best = b
			best_d = d
	if best:
		best.finger = i
		best.pulse = 1.0
		_press(best)
	elif p.distance_to(joystick_home()) < _joy_r * 1.6 or (p.x < size.x * 0.42 and p.y > size.y * 0.22):
		if _joy_finger < 0:
			_joy_finger = i
			_joy_origin = p
			_joy = Vector2.ZERO
	elif _look_finger < 0:
		_look_finger = i


func _touch_move(i: int, p: Vector2, rel: Vector2) -> void:
	if i == _joy_finger:
		var v := p - _joy_origin
		if v.length() > _joy_r * 1.35:
			_joy_origin = p - v.normalized() * _joy_r * 1.35 # the stick follows the thumb
			v = p - _joy_origin
		_joy = (v / _joy_r).limit_length(1.35)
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
		"training": (scores_pressed if _match else training_pressed).emit()
		"command": command_pressed.emit()
		_:
			if b.id.begins_with("ability_"):
				if not b.ability.can_activate():
					Sfx.play("empty", -12)
				player.input.press_ability(int(b.id.trim_prefix("ability_")))


func _process(delta: float) -> void:
	if player == null:
		return
	_t += delta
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
	queue_redraw()


func _draw() -> void:
	if player == null:
		return
	var op: float = Settings.get_value("button_opacity")
	var r := _joy_r
	var c := _joy_origin if _joy_finger >= 0 else joystick_home()
	draw_circle(c, r, Color(0.02, 0.05, 0.04, 0.34 * op))
	draw_arc(c, r, 0, TAU, 48, Color(UIKit.WHITE, 0.55 * op), 2.5, true)
	for i in 4:
		var a := i * PI / 2
		var d := Vector2(cos(a), sin(a))
		var q := Vector2(-d.y, d.x)
		draw_polyline([c + d * r * 0.72 + q * 7, c + d * r * 0.83, c + d * r * 0.72 - q * 7], Color(UIKit.WHITE, 0.5 * op), 2.5, true)
	draw_circle(c + _joy.limit_length(1.0) * r * 0.72, r * 0.39, Color(UIKit.GREEN if player.sprinting else UIKit.WHITE, (0.9 if _joy_finger >= 0 else 0.45) * op))
	for b in _btns:
		if b.id == "recharge" and not player.abilities.primary is MagazineWeapon:
			continue
		if b.id == "command" and not _match:
			continue
		if b.ability and b.ability.data.is_ultimate:
			_draw_ultimate(b, op)
		else:
			_draw_button(b, op)


func _draw_button(b: Btn, op: float) -> void:
	var r := b.radius * (1.0 - 0.07 * b.pulse)
	var on := (b.id == "crouch" and player.crouching) or (b.id == "sprint" and (_sprint_lock or player.sprinting)) or (b.id == "view" and player.rig.first_person)
	var a := b.ability
	var cooling := a != null and b.id != "attack" and a.cooldown_left > 0.0 and not a.active
	var base := Color(0.02, 0.05, 0.045, 0.55 * op)
	if b.id == "attack":
		base = Color(b.tint.darkened(0.62), 0.66 * op)
	if on or (a and a.active):
		base = Color((b.tint if a else UIKit.GREEN_DIM).darkened(0.35), 0.78 * op)
	base = base.lerp(Color(b.tint, 0.75 * op), b.pulse * 0.45)
	draw_circle(b.pos, r, base)
	draw_arc(b.pos, r, 0, TAU, 56, Color(b.tint, (0.3 if cooling else 0.9) * op), 3.0 if b.radius > 45 else 2.2, true)
	if b.id == "attack":
		_draw_primary_ring(b, r, op)
	var s := r * (0.98 if b.radius > 60 else 1.06)
	draw_texture_rect(b.icon, Rect2(b.pos - Vector2(s, s) * 0.5, Vector2(s, s)), false, Color(1, 1, 1, (0.22 if cooling else 0.95) * op))
	if cooling:
		var k := a.cooldown_left / maxf(a.data.cooldown, 0.01)
		draw_arc(b.pos, r + 5, -PI / 2, -PI / 2 + TAU * (1.0 - k), 48, Color(b.tint, 0.95 * op), 4.5, true)
		_text(b.pos, "%.1f" % a.cooldown_left if a.cooldown_left < 1.0 else str(ceili(a.cooldown_left)), r * 0.78, op)
	elif a and a.active and a.data.duration >= 1.0:
		draw_arc(b.pos, r + 5, -PI / 2, -PI / 2 + TAU * a.time_left / a.data.duration, 48, Color(UIKit.WHITE, 0.95 * op), 4.5, true)


func _draw_primary_ring(b: Btn, r: float, op: float) -> void:
	var p := player.abilities.primary
	var frac := 1.0
	var col := UIKit.GOLD
	if p is MagazineWeapon:
		frac = 1.0 - p.recharge_left / p.recharge_time if p.is_recharging() else float(p.ammo) / p.max_ammo
		col = UIKit.GREEN if p.is_recharging() else UIKit.GOLD
	elif p is EnergyBow:
		frac = p.charge
		col = UIKit.WHITE if p.charge >= 1.0 else b.tint
	elif p is DualBlades:
		frac = (p.combo if p.combo > 0 else 3) / 3.0
		col = b.tint
	draw_arc(b.pos, r + 7, -PI / 2, -PI / 2 + TAU * frac, 64, Color(col, 0.95 * op), 5.0, true)


func _draw_ultimate(b: Btn, op: float) -> void:
	var u := player.ultimate
	var full := u.is_ready()
	var beat := 0.5 + 0.5 * sin(_t * 6.0) if full else 0.0
	var r := b.radius * (1.0 - 0.07 * b.pulse + 0.05 * beat)
	var active := b.ability.active
	if full:
		draw_circle(b.pos, r + 10 + 5 * beat, Color(player.hero.accent, (0.16 + 0.16 * beat) * op))
	draw_circle(b.pos, r, Color(player.hero.accent.darkened(0.45 if full or active else 0.82), 0.75 * op))
	draw_arc(b.pos, r, 0, TAU, 64, Color(UIKit.WHITE, 0.25 * op), 6.0, true)
	var k := b.ability.time_left / b.ability.data.duration if active else u.percent / 100.0
	if k > 0.004:
		draw_arc(b.pos, r, -PI / 2, -PI / 2 + TAU * k, 72, Color(UIKit.WHITE if active else (UIKit.GOLD if full else player.hero.accent.lightened(0.2)), op), 6.0, true)
	var s := r * 1.0
	draw_texture_rect(b.icon, Rect2(b.pos - Vector2(s, s) * 0.5 - Vector2(0, 0 if full else r * 0.14), Vector2(s, s) * (1.0 if full else 0.9)), false, Color(1, 1, 1, (0.95 if full or active else 0.38) * op))
	if active:
		_text(b.pos + Vector2(0, r * 0.62), str(ceili(b.ability.time_left)), r * 0.52, op)
	elif not full:
		_text(b.pos + Vector2(0, r * 0.56), "%d%%" % int(u.percent), r * 0.46, op)


func _text(at: Vector2, t: String, px: float, op: float) -> void:
	var f := UIKit.font("bold")
	var fs := int(px)
	var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var p := at + Vector2(-w * 0.5, fs * 0.34)
	draw_string_outline(f, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 8, Color(0, 0.03, 0.02, 0.9 * op))
	draw_string(f, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, op))
