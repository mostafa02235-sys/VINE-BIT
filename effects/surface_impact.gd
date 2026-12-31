class_name SurfaceImpact
extends Node3D
## Pooled debris that depends on what was hit: sparks on metal, dust and chips on concrete,
## leaves on grass, soil on dirt, drops and rings on water.

const KINDS := {
	"metal": {"tex": "fx_spark", "n": 16, "size": Vector2(0.035, 0.30), "v": [4.0, 10.0], "g": -14.0, "a": Color(1.0, 0.86, 0.45), "b": Color(1.0, 0.35, 0.08, 0.0), "life": 0.42, "add": true, "align": true, "puff": Color(0.5, 0.5, 0.5, 0.10)},
	"concrete": {"tex": "fx_shard", "n": 11, "size": Vector2(0.09, 0.09), "v": [2.0, 5.5], "g": -13.0, "a": Color(0.74, 0.73, 0.70), "b": Color(0.6, 0.6, 0.58, 0.0), "life": 0.6, "add": false, "align": false, "puff": Color(0.80, 0.79, 0.76, 0.55)},
	"grass": {"tex": "fx_leaf", "n": 13, "size": Vector2(0.13, 0.13), "v": [1.4, 4.2], "g": -5.5, "a": Color(0.45, 0.72, 0.24), "b": Color(0.36, 0.55, 0.16, 0.0), "life": 0.95, "add": false, "align": false, "puff": Color(0.50, 0.55, 0.36, 0.22)},
	"dirt": {"tex": "fx_shard", "n": 12, "size": Vector2(0.10, 0.10), "v": [1.8, 4.8], "g": -12.0, "a": Color(0.50, 0.37, 0.24), "b": Color(0.45, 0.33, 0.22, 0.0), "life": 0.6, "add": false, "align": false, "puff": Color(0.66, 0.53, 0.38, 0.5)},
	"water": {"tex": "fx_drop", "n": 22, "size": Vector2(0.06, 0.17), "v": [2.5, 6.5], "g": -13.0, "a": Color(0.80, 0.97, 1.0, 0.9), "b": Color(0.6, 0.9, 1.0, 0.0), "life": 0.7, "add": false, "align": true, "puff": Color(0.85, 0.97, 1.0, 0.30)},
}
static var _materials := {}
var _t := 9.0
var _bits: GPUParticles3D
var _puff: GPUParticles3D
var _kind := ""


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_bits = _emitter(22)
	_puff = _emitter(6)
	var m := ParticleProcessMaterial.new()
	m.direction = Vector3.UP
	m.spread = 38.0
	m.initial_velocity_min = 0.5
	m.initial_velocity_max = 1.7
	m.damping_min = 1.5
	m.damping_max = 2.5
	m.gravity = Vector3(0, 0.5, 0)
	m.angle_min = -180
	m.angle_max = 180
	m.scale_min = 0.6
	m.scale_max = 1.2
	m.scale_curve = _grow()
	m.color_ramp = _ramp(Color.WHITE, Color(1, 1, 1, 0))
	_puff.process_material = m
	_puff.lifetime = 0.8
	var q := QuadMesh.new()
	q.size = Vector2(0.75, 0.75)
	q.material = MaterialLibrary.fx("fx_smoke", Color.WHITE, true, false)
	_puff.draw_pass_1 = q
	set_process(false)


func _emitter(n: int) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = n
	p.one_shot = true
	p.explosiveness = 0.95
	p.emitting = false
	p.visibility_aabb = AABB(Vector3(-4, -3, -4), Vector3(8, 7, 8))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	return p


static func _grow() -> CurveTexture:
	var c := Curve.new()
	c.add_point(Vector2(0, 0.35))
	c.add_point(Vector2(1, 1.0))
	var t := CurveTexture.new()
	t.curve = c
	return t


static func _ramp(a: Color, b: Color) -> GradientTexture1D:
	var g := Gradient.new()
	g.set_color(0, a)
	g.set_color(1, b)
	g.add_point(0.65, Color(a.lerp(b, 0.4), a.a * 0.85))
	var t := GradientTexture1D.new()
	t.gradient = g
	return t


## Process material and quad for one surface, built once.
static func _look(kind: String) -> Array:
	if _materials.has(kind):
		return _materials[kind]
	var k: Dictionary = KINDS[kind]
	var m := ParticleProcessMaterial.new()
	m.direction = Vector3.UP
	m.spread = 52.0
	m.initial_velocity_min = k.v[0]
	m.initial_velocity_max = k.v[1]
	m.gravity = Vector3(0, k.g, 0)
	m.scale_min = 0.55
	m.scale_max = 1.35
	m.color_ramp = _ramp(k.a, k.b)
	if k.align:
		m.particle_flag_align_y = true
	else:
		m.angle_min = -180
		m.angle_max = 180
		m.angular_velocity_min = -320
		m.angular_velocity_max = 320
	var q := QuadMesh.new()
	q.size = k.size
	var mat: StandardMaterial3D = MaterialLibrary.fx(k.tex, Color.WHITE, true, k.add)
	if k.align:
		mat = mat.duplicate()
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y if kind == "water" else BaseMaterial3D.BILLBOARD_DISABLED
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	q.material = mat
	_materials[kind] = [m, q]
	return _materials[kind]


func is_free() -> bool:
	return _t > 1.0


func play(pos: Vector3, normal: Vector3, kind: String, size := 1.0, bits := true) -> void:
	_t = 0.0
	visible = true
	var n := normal.normalized()
	global_transform = Transform3D(Basis(Quaternion(Vector3.UP, n)) if n.dot(Vector3.UP) > -0.99 else Basis(Vector3.RIGHT, PI), pos)
	scale = Vector3.ONE * size
	var share: float = Settings.detail("particles")
	if bits:
		if kind != _kind:
			_kind = kind
			var look := _look(kind)
			_bits.process_material = look[0]
			_bits.draw_pass_1 = look[1]
			_bits.lifetime = KINDS[kind].life
		_bits.amount_ratio = share * float(KINDS[kind].n) / 22.0
		_bits.restart()
		_bits.emitting = true
	(_puff.process_material as ParticleProcessMaterial).color = KINDS[kind].puff
	_puff.amount_ratio = maxf(share, 0.4)
	_puff.restart()
	_puff.emitting = true
	set_process(true)


func _process(delta: float) -> void:
	_t += delta
	if _t > 1.0:
		visible = false
		set_process(false)
