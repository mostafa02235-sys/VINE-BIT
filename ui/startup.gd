extends Control
## Startup: animated logo, drifting bits, real threaded loading of the lobby, fade into it.

var _logo := VineLogo.new()
var _bar: ProgressBar
var _pct: Label
var _time := 0.0
var _shown := 0.0
var _done := false


func _ready() -> void:
	theme = UIKit.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var m := ShaderMaterial.new()
	m.shader = load("res://ui/startup_bg.gdshader")
	bg.material = m
	add_child(bg)
	add_child(_particles())
	_logo.t = 0.0
	add_child(_logo)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	box.offset_left = -230
	box.offset_right = 230
	box.offset_top = -112
	box.offset_bottom = -56
	box.add_theme_constant_override("separation", 8)
	add_child(box)
	_pct = UIKit.label("", 22, UIKit.MUTED, false, "bold")
	_pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_pct)
	_bar = UIKit.bar(UIKit.GREEN, 7)
	box.add_child(_bar)
	box.modulate.a = 0.0
	create_tween().tween_property(box, "modulate:a", 1.0, 0.5).set_delay(0.5)
	resized.connect(_place)
	_place()
	ResourceLoader.load_threaded_request(Router.LOBBY)


func _place() -> void:
	var h := 150.0
	_logo.size = Vector2(_logo.width_for(h), h)
	_logo.position = (size - _logo.size) * 0.5 - Vector2(0, 34)


func _particles() -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.amount = 46
	p.lifetime = 7.0
	p.preprocess = 6.0
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(1100, 40)
	p.position = Vector2(780, 780)
	p.direction = Vector2(0.15, -1)
	p.spread = 14
	p.gravity = Vector2.ZERO
	p.initial_velocity_min = 40
	p.initial_velocity_max = 130
	p.scale_amount_min = 2.0
	p.scale_amount_max = 7.0
	var g := Gradient.new()
	g.set_color(0, Color(UIKit.GREEN, 0.0))
	g.set_color(1, Color(UIKit.GREEN, 0.0))
	g.add_point(0.3, Color(UIKit.GREEN, 0.5))
	p.color_ramp = g
	return p


func _process(delta: float) -> void:
	_time += delta
	_logo.t = clampf(_time / 1.7, 0, 1)
	if _done:
		return
	var pr := []
	var st := ResourceLoader.load_threaded_get_status(Router.LOBBY, pr)
	_shown = move_toward(_shown, pr[0] * 100.0, delta * 160.0)
	_bar.value = _shown
	_pct.text = "Loading %d%%" % int(_shown)
	if st == ResourceLoader.THREAD_LOAD_LOADED and _time > 2.3 and _shown >= 99.0:
		_done = true
		_enter()
	elif st == ResourceLoader.THREAD_LOAD_FAILED or st == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		_pct.text = "The lobby could not be loaded. Please reinstall the game."
		_done = true


func _enter() -> void:
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.4)
	await tw.finished
	Router.swap(ResourceLoader.load_threaded_get(Router.LOBBY))
