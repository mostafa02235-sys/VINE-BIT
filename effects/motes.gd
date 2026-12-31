class_name Motes
extends Node3D
## Pooled energy motes: rising sparks for healing, eliminations and respawns, or flying shards
## for a breaking shield.

var _t := 9.0
var _p: GPUParticles3D
var _shards := false


func _init(as_shards := false) -> void:
	_shards = as_shards


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_p = GPUParticles3D.new()
	_p.amount = 90 if _shards else 46
	_p.lifetime = 1.3 if _shards else 1.2
	_p.one_shot = true
	_p.explosiveness = 0.98 if _shards else 0.35
	_p.emitting = false
	_p.visibility_aabb = AABB(Vector3(-12, -8, -12), Vector3(24, 20, 24))
	_p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ParticleProcessMaterial.new()
	if _shards:
		m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE_SURFACE
		m.emission_sphere_radius = 1.0
		m.spread = 180.0
		m.radial_velocity_min = 2.0
		m.radial_velocity_max = 6.0
		m.gravity = Vector3(0, -7, 0)
		m.angular_velocity_min = -260
		m.angular_velocity_max = 260
	else:
		m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		m.emission_box_extents = Vector3(0.38, 0.85, 0.32)
		m.direction = Vector3.UP
		m.spread = 22.0
		m.initial_velocity_min = 0.5
		m.initial_velocity_max = 2.0
		m.gravity = Vector3(0, 1.3, 0)
	m.angle_min = -180
	m.angle_max = 180
	m.scale_min = 0.5
	m.scale_max = 1.4
	m.color_ramp = SurfaceImpact._ramp(Color.WHITE, Color(1, 1, 1, 0))
	_p.process_material = m
	var q := QuadMesh.new()
	q.size = Vector2(0.42, 0.42) if _shards else Vector2(0.11, 0.11)
	q.material = MaterialLibrary.fx("fx_shard" if _shards else "fx_soft")
	_p.draw_pass_1 = q
	add_child(_p)
	visible = false
	set_process(false)


func is_free() -> bool:
	return _t > 1.5


func play(pos: Vector3, color: Color, size: float) -> void:
	_t = 0.0
	visible = true
	global_position = pos
	var m := _p.process_material as ParticleProcessMaterial
	m.color = color.lightened(0.3)
	if _shards:
		m.emission_sphere_radius = size
	else:
		scale = Vector3.ONE * size
	_p.amount_ratio = Settings.detail("particles")
	_p.restart()
	_p.emitting = true
	set_process(true)


func _process(delta: float) -> void:
	_t += delta
	if _t > 1.5:
		visible = false
		set_process(false)
