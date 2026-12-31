class_name ImpactBurst
extends Node3D
## Pooled flash + shock ring + sparks + flame puff.

var _t := 1.0
var _size := 1.0
var _calm := 1.0
var _sparks: GPUParticles3D
var _flame: GPUParticles3D
var _ring: MeshInstance3D
var _flash: MeshInstance3D
var _ring_mat: StandardMaterial3D
var _flash_mat: StandardMaterial3D


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_sparks = _particles(18, 0.5, "fx_soft", Vector2(0.11, 0.11), 3.0, 9.0, Vector3(0, -13, 0))
	_flame = _particles(9, 0.45, "fx_smoke", Vector2(0.9, 0.9), 0.4, 1.8, Vector3(0, 1.5, 0))
	_ring_mat = MaterialLibrary.fx("fx_ring", Color.WHITE, false).duplicate()
	_flash_mat = MaterialLibrary.fx("fx_soft", Color.WHITE, false).duplicate()
	_ring = _quad(_ring_mat)
	_flash = _quad(_flash_mat)
	visible = false
	set_process(false)


func _quad(m: Material) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.material = m
	var i := MeshInstance3D.new()
	i.mesh = q
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(i)
	return i


func _particles(n: int, life: float, tex: String, size: Vector2, v0: float, v1: float, g: Vector3) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = n
	p.lifetime = life
	p.one_shot = true
	p.explosiveness = 1.0
	p.emitting = false
	p.visibility_aabb = AABB(Vector3(-5, -5, -5), Vector3(10, 10, 10))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ParticleProcessMaterial.new()
	m.spread = 180.0
	m.initial_velocity_min = v0
	m.initial_velocity_max = v1
	m.gravity = g
	m.angle_min = -180
	m.angle_max = 180
	m.scale_min = 0.6
	m.scale_max = 1.3
	var gr := Gradient.new()
	gr.set_color(0, Color(1, 1, 1, 1))
	gr.set_color(1, Color(1, 0.3, 0.2, 0))
	var gt := GradientTexture1D.new()
	gt.gradient = gr
	m.color_ramp = gt
	p.process_material = m
	var q := QuadMesh.new()
	q.size = size
	q.material = MaterialLibrary.fx(tex)
	p.draw_pass_1 = q
	add_child(p)
	return p


func is_free() -> bool:
	return _t >= 0.6


func play(pos: Vector3, color: Color, size: float) -> void:
	global_position = pos
	scale = Vector3.ONE * size
	visible = true
	_t = 0.0
	_size = size
	for p: GPUParticles3D in [_sparks, _flame]:
		(p.process_material as ParticleProcessMaterial).color = color.lightened(0.25)
		p.amount_ratio = Settings.detail("particles")
		p.restart()
		p.emitting = true
	_ring_mat.albedo_color = color
	_flash_mat.albedo_color = color.lightened(0.4)
	_calm = 0.25 if Settings.get_value("reduced_flash") else 1.0
	set_process(true)


func _process(delta: float) -> void:
	_t += delta
	var k := clampf(_t / 0.28, 0, 1)
	_ring.scale = Vector3.ONE * lerpf(0.3, 1.9, 1.0 - pow(1.0 - k, 3.0)) * _size
	_ring_mat.albedo_color.a = 1.0 - k
	_flash.scale = Vector3.ONE * lerpf(2.0, 0.6, k) * _size
	_flash_mat.albedo_color.a = maxf(1.0 - _t / 0.14, 0.0) * _calm
	if _t >= 0.6:
		visible = false
		set_process(false)
