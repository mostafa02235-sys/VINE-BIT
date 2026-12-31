class_name FlamePatch
extends Node3D
## Pooled patch of ground fire left by Fire Dash.

const LIFE := 1.9
var _t := LIFE
var _p := GPUParticles3D.new()


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_p.amount = 14
	_p.lifetime = 0.6
	_p.emitting = false
	_p.visibility_aabb = AABB(Vector3(-2, -1, -2), Vector3(4, 4, 4))
	_p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(0.5, 0.05, 0.5)
	m.direction = Vector3.UP
	m.spread = 12
	m.gravity = Vector3(0, 1.5, 0)
	m.initial_velocity_min = 0.8
	m.initial_velocity_max = 2.0
	m.angle_min = -180
	m.angle_max = 180
	m.scale_min = 0.6
	m.scale_max = 1.3
	var g := Gradient.new()
	g.set_color(0, Color(1, 0.75, 0.25, 0.9))
	g.set_color(1, Color(0.4, 0.02, 0.02, 0))
	g.add_point(0.4, Color(1, 0.28, 0.05, 0.8))
	var gt := GradientTexture1D.new()
	gt.gradient = g
	m.color_ramp = gt
	_p.process_material = m
	var q := QuadMesh.new()
	q.size = Vector2(0.8, 0.8)
	q.material = MaterialLibrary.fx("fx_smoke", Color.WHITE, true, false)
	_p.draw_pass_1 = q
	add_child(_p)
	set_process(false)


func is_free() -> bool:
	return _t >= LIFE + 0.6


func play(pos: Vector3) -> void:
	global_position = pos + Vector3.UP * 0.1
	_t = 0.0
	_p.amount_ratio = Settings.detail("particles")
	_p.emitting = true
	set_process(true)


func _process(delta: float) -> void:
	_t += delta
	if _t >= LIFE and _p.emitting:
		_p.emitting = false
	if _t >= LIFE + 0.6:
		set_process(false)
