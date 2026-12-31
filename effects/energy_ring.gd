class_name EnergyRing
extends Node3D
## Pooled expanding ground ring, or (dome = true) an expanding half-transparent shell.

var _t := 1.0
var _time := 0.5
var _radius := 1.0
var _dome := false
var _mesh := MeshInstance3D.new()
var _mat := StandardMaterial3D.new()


func _init(as_dome := false) -> void:
	_dome = as_dome


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat.disable_fog = true
	if _dome:
		var s := SphereMesh.new()
		s.radius = 1.0
		s.height = 2.0
		s.radial_segments = 32
		s.rings = 14
		_mat.rim_enabled = false
		s.material = _mat
		_mesh.mesh = s
	else:
		var t := TorusMesh.new()
		t.inner_radius = 0.965
		t.outer_radius = 1.0
		t.rings = 56
		t.ring_segments = 6
		t.material = _mat
		_mesh.mesh = t
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh)
	visible = false
	set_process(false)


func is_free() -> bool:
	return _t >= 1.0


func play(pos: Vector3, color: Color, radius: float, time: float) -> void:
	global_position = pos + (Vector3.ZERO if _dome else Vector3.UP * 0.25)
	_radius = radius
	_time = time
	_t = 0.0
	_mat.albedo_color = color.lightened(0.2)
	visible = true
	set_process(true)
	_process(0.0)


func _process(delta: float) -> void:
	_t = minf(_t + delta / _time, 1.0)
	var k := 1.0 - pow(1.0 - _t, 2.5)
	_mesh.scale = Vector3(1, 1.0 if _dome else 4.0, 1) * maxf(_radius * k, 0.05)
	_mat.albedo_color.a = (1.0 - _t) * (0.22 if _dome else 0.95)
	if _t >= 1.0:
		visible = false
		set_process(false)
