class_name DamageNumber
extends Label3D
## Pooled floating damage number.

var _t := 1.0
var _origin := Vector3.ZERO
var _drift := Vector3.ZERO
var _big := 1.0


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	billboard = BaseMaterial3D.BILLBOARD_ENABLED
	no_depth_test = true
	font = UIKit.font("black")
	font_size = 72
	outline_size = 18
	outline_modulate = Color(0.05, 0.0, 0.0, 0.9)
	pixel_size = 0.0058
	visible = false
	set_process(false)


func is_free() -> bool:
	return _t >= 0.85


func play(pos: Vector3, value: String, color: Color, strong: bool) -> void:
	text = value
	_big = 1.35 if strong else 1.0
	_origin = pos
	_drift = Vector3(randf_range(-0.5, 0.5), 1.1, randf_range(-0.5, 0.5))
	modulate = color
	_t = 0.0
	visible = true
	set_process(true)
	_process(0.0)


func _process(delta: float) -> void:
	_t += delta
	global_position = _origin + _drift * (1.0 - pow(1.0 - minf(_t / 0.85, 1.0), 2.0))
	var cam := get_viewport().get_camera_3d()
	var d := clampf(cam.global_position.distance_to(global_position) / 11.0, 0.22, 5.0) if cam else 1.0
	scale = Vector3.ONE * d * _big * (1.0 + 0.7 * maxf(1.0 - _t / 0.12, 0.0))
	modulate.a = clampf((0.85 - _t) / 0.3, 0, 1)
	outline_modulate.a = modulate.a * 0.9
	if _t >= 0.85:
		visible = false
		set_process(false)
