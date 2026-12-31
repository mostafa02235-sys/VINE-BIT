class_name GameHud
extends CanvasLayer
## In-match HUD: crosshair, health, orbs, hit feedback, pause and elimination screens.

var player: Player
var controls := TouchControls.new()
var _root := Control.new()
var _safe := Control.new()
var _reticle := Reticle.new()
var _hp_bar: ProgressBar
var _hp_label: Label
var _ammo_label: Label
var _pips := OrbPips.new()
var _fps: Label
var _score: Label
var _acc: Label
var _toast: Label
var _toast_tw: Tween
var _vignette: ColorRect
var _pause: Control
var _dead: Control
var _dead_label: Label
var _dead_left := 0.0
var _shots0 := 0
var _hits0 := 0


func setup(p: Player) -> void:
	player = p
	_shots0 = GameState.stats.shots
	_hits0 = GameState.stats.hits
	_root.theme = UIKit.theme()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_vignette = ColorRect.new()
	_vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sm := ShaderMaterial.new()
	sm.shader = load("res://ui/damage_vignette.gdshader")
	_vignette.material = sm
	_vignette.visible = false
	_root.add_child(_vignette)
	_reticle.player = p
	_reticle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_reticle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_reticle)
	_root.add_child(controls)
	controls.setup(p)
	controls.pause_pressed.connect(set_paused.bind(true))
	_root.add_child(_safe)
	_safe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.fit_safe_area(_safe)
	_build_status()
	_build_score()
	p.health.damaged.connect(_on_damaged)
	p.health.restored.connect(_refresh_health)
	p.orbs.ammo_changed.connect(func(_a: int, _m: int) -> void: _refresh_ammo())
	p.orbs.hit.connect(func(_d: float, elim: bool) -> void:
		_reticle.hit(elim)
		Sfx.play("hit_marker", -3 if elim else -8, 0.03)
		Settings.vibrate(20 if elim else 8))
	p.respawned.connect(func() -> void:
		_dead.visible = false
		controls.enabled = true)
	Settings.changed.connect(func(k: String) -> void:
		if k == "show_fps":
			_fps.visible = Settings.get_value("show_fps"))
	_refresh_health()
	_refresh_ammo()


func _build_status() -> void:
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	box.offset_left = -190
	box.offset_right = 190
	box.offset_top = -92
	box.offset_bottom = -4
	box.add_theme_constant_override("separation", 5)
	_safe.add_child(box)
	var ammo := HBoxContainer.new()
	ammo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ammo.alignment = BoxContainer.ALIGNMENT_CENTER
	ammo.add_theme_constant_override("separation", 12)
	box.add_child(ammo)
	_ammo_label = UIKit.label("10", 34, UIKit.WHITE, true)
	_ammo_label.custom_minimum_size.x = 40
	_ammo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ammo.add_child(_ammo_label)
	_pips.player = player
	_pips.custom_minimum_size = Vector2(238, 26)
	_pips.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_pips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ammo.add_child(_pips)
	_hp_bar = UIKit.bar(UIKit.GREEN, 20)
	box.add_child(_hp_bar)
	_hp_label = UIKit.label("", 19, UIKit.WHITE, false, "bold")
	_hp_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hp_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hp_label.add_theme_constant_override("outline_size", 6)
	_hp_label.add_theme_color_override("font_outline_color", Color(0, 0.05, 0.02, 0.85))
	_hp_bar.add_child(_hp_label)


func _build_score() -> void:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 22)
	_safe.add_child(row)
	var a := UIKit.label("VINE ARENA", 26, UIKit.WHITE, true)
	row.add_child(a)
	_score = UIKit.label("Eliminations 0", 22, UIKit.GREEN, false, "bold")
	_score.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(_score)
	_acc = UIKit.label("Accuracy –", 22, UIKit.MUTED)
	row.add_child(_acc)
	_fps = UIKit.label("", 22, UIKit.GOLD, false, "bold")
	_fps.visible = Settings.get_value("show_fps")
	row.add_child(_fps)
	for l: Label in [a, _score, _acc, _fps]:
		l.add_theme_constant_override("outline_size", 7)
		l.add_theme_color_override("font_outline_color", Color(0, 0.05, 0.03, 0.7))
	_toast = UIKit.label("", 34, UIKit.WHITE, true)
	_toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_toast.offset_left = -300
	_toast.offset_right = 300
	_toast.offset_top = 92
	_toast.offset_bottom = 136
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.add_theme_constant_override("outline_size", 10)
	_toast.add_theme_color_override("font_outline_color", Color(0, 0.05, 0.03, 0.8))
	_toast.modulate.a = 0
	_root.add_child(_toast)
	_dead = ColorRect.new()
	_dead.color = Color(0.10, 0.0, 0.0, 0.55)
	_dead.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dead.visible = false
	_root.add_child(_dead)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	v.grow_horizontal = Control.GROW_DIRECTION_BOTH
	v.grow_vertical = Control.GROW_DIRECTION_BOTH
	_dead.add_child(v)
	var t := UIKit.label("ELIMINATED", 84, UIKit.EMBER, true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	_dead_label = UIKit.label("", 28)
	_dead_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_dead_label)


func on_elimination(total: int, moving: bool) -> void:
	_score.text = "Eliminations %d" % total
	_toast.text = "Moving target down  +15 XP" if moving else "Target down  +10 XP"
	if _toast_tw:
		_toast_tw.kill()
	_toast_tw = create_tween()
	_toast.modulate.a = 1.0
	_toast.pivot_offset = _toast.size * 0.5
	_toast.scale = Vector2.ONE * 1.25
	_toast_tw.tween_property(_toast, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_toast_tw.tween_interval(0.9)
	_toast_tw.tween_property(_toast, "modulate:a", 0.0, 0.35)


func show_eliminated(time: float) -> void:
	_dead_left = time
	_dead.visible = true
	controls.release_all()
	controls.enabled = false


func _on_damaged(_amount: float, from: Vector3) -> void:
	_refresh_health()
	_reticle.damage_from(from)
	_vignette.visible = true
	var m := _vignette.material as ShaderMaterial
	var tw := create_tween()
	tw.tween_method(func(v: float) -> void: m.set_shader_parameter("amount", v), 1.0, 0.0, 0.7)
	tw.tween_callback(func() -> void: _vignette.visible = false)


func _refresh_health() -> void:
	var h := player.health
	_hp_bar.max_value = h.max_health
	_hp_bar.value = h.health
	_hp_label.text = "%d / %d" % [ceili(h.health), int(h.max_health)]
	var s := _hp_bar.get_theme_stylebox("fill") as StyleBoxFlat
	s.bg_color = UIKit.GREEN_DIM.lightened(0.12) if h.health > h.max_health * 0.35 else UIKit.EMBER


func _refresh_ammo() -> void:
	_ammo_label.text = str(player.orbs.ammo)
	_ammo_label.add_theme_color_override("font_color", UIKit.EMBER if player.orbs.ammo <= 2 else UIKit.WHITE)


func _process(delta: float) -> void:
	if player == null:
		return
	if _fps.visible:
		_fps.text = "%d FPS" % Engine.get_frames_per_second()
	var shots: int = GameState.stats.shots - _shots0
	if shots > 0:
		_acc.text = "Accuracy %d%%" % int(100.0 * (GameState.stats.hits - _hits0) / shots)
	if _dead.visible:
		_dead_left = maxf(_dead_left - delta, 0.0)
		_dead_label.text = "Back in %d" % ceili(_dead_left)


func _notification(what: int) -> void:
	if player == null or not is_inside_tree():
		return
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		set_paused(not get_tree().paused)
	elif what == NOTIFICATION_APPLICATION_PAUSED and _pause == null:
		set_paused(true)


func set_paused(on: bool) -> void:
	if Router.busy or on == (_pause != null):
		return
	get_tree().paused = on
	controls.release_all()
	if not on:
		_pause.queue_free()
		_pause = null
		GameState.save_profile()
		return
	_pause = PauseMenu.new()
	_pause.process_mode = Node.PROCESS_MODE_ALWAYS
	_pause.resume.connect(set_paused.bind(false))
	_pause.respawn.connect(func() -> void:
		set_paused(false)
		if player.health.is_alive():
			player.respawn())
	_pause.leave.connect(func() -> void:
		GameState.save_profile()
		Router.go(Router.LOBBY, "LOBBY", "Heading back"))
	_root.add_child(_pause)


class Reticle:
	extends Control
	## Crosshair, hit marker and directional damage arcs.
	var player: Player
	var _hit := 0.0
	var _elim := false
	var _spread := 0.0
	var _arcs: Array = []

	func hit(elim: bool) -> void:
		_hit = 1.0
		_elim = elim

	func damage_from(p: Vector3) -> void:
		_arcs.append([p, 1.0])

	func _process(delta: float) -> void:
		_hit = maxf(_hit - delta * 4.0, 0.0)
		var want := clampf(player.velocity.length() / 9.0, 0, 1) * 9.0 + player.rig.arms._kick * 8.0
		_spread = lerpf(_spread, want, 1.0 - exp(-14.0 * delta))
		for a: Array in _arcs:
			a[1] -= delta * 0.9
		_arcs = _arcs.filter(func(a: Array) -> bool: return a[1] > 0.0)
		queue_redraw()

	func _draw() -> void:
		if not player.health.is_alive():
			return
		var c := size * 0.5
		var g := 8.0 + _spread
		for i in 4:
			var d := Vector2.RIGHT.rotated(i * PI / 2)
			draw_line(c + d * (g - 1), c + d * (g + 11), Color(0, 0, 0, 0.55), 5.0)
			draw_line(c + d * g, c + d * (g + 10), UIKit.WHITE, 2.6)
		draw_circle(c, 2.6, Color(0, 0, 0, 0.5))
		draw_circle(c, 1.8, UIKit.GREEN)
		if _hit > 0.0:
			var col := Color(UIKit.EMBER if _elim else UIKit.WHITE, _hit)
			var k := 13.0 + (1.0 - _hit) * 7.0
			for i in 4:
				var d := Vector2.RIGHT.rotated(PI / 4 + i * PI / 2)
				draw_line(c + d * k, c + d * (k + (17.0 if _elim else 12.0)), col, 4.0 if _elim else 3.2, true)
		for a: Array in _arcs:
			var to: Vector3 = a[0] - player.global_position
			var ang := atan2(to.x, -to.z) + player.rig.yaw - PI / 2
			draw_arc(c, 150, ang - 0.32, ang + 0.32, 20, Color(UIKit.EMBER, a[1]), 11.0, true)


class OrbPips:
	extends Control
	## Ten little billiard orbs: one per remaining shot; refills while recharging.
	var player: Player

	func _process(_d: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var f := player.orbs
		var step := size.x / f.max_ammo
		var fill := float(f.ammo)
		var charging := f.is_recharging()
		if charging:
			fill = (1.0 - f.recharge_left / f.recharge_time) * f.max_ammo
		for i in f.max_ammo:
			var p := Vector2(step * (i + 0.5), size.y * 0.5)
			draw_circle(p, 9.5, Color(0.02, 0.04, 0.03, 0.7))
			var k := clampf(fill - i, 0, 1)
			if k > 0.0:
				draw_circle(p, 8.5 * k, UIKit.GREEN_DIM if charging else Color("e0261c"))
				if not charging:
					draw_circle(p + Vector2(-1.2, -1.2), 3.6, Color("ffe9df"))


class PauseMenu:
	extends ColorRect
	signal resume
	signal respawn
	signal leave

	func _ready() -> void:
		color = Color(0.01, 0.03, 0.025, 0.82)
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var v := VBoxContainer.new()
		v.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		v.offset_left = -180
		v.offset_right = 180
		v.grow_vertical = Control.GROW_DIRECTION_BOTH
		v.add_theme_constant_override("separation", 14)
		add_child(v)
		var t := UIKit.label("PAUSED", 64, UIKit.WHITE, true)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(t)
		for b: Array in [["Resume", "play", true, resume], ["Settings", "settings", false, null], ["Respawn", "recharge", false, respawn], ["Return to lobby", "home", false, leave]]:
			var btn := UIKit.button(b[0], b[1], b[2], 28, Vector2(360, 66))
			btn.name = String(b[0]).to_pascal_case()
			v.add_child(btn)
			if b[3] == null:
				btn.pressed.connect(func() -> void: add_child(SettingsPanel.new()))
			else:
				btn.pressed.connect((b[3] as Signal).emit)
