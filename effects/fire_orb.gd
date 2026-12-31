class_name FireOrb
extends Node3D
## Pooled fire-orb projectile. Sweeps a sphere each physics step so it never tunnels through walls.

const RADIUS := 0.17
const LIFE := 3.0
const MASK := 1 | 4

var _vel := Vector3.ZERO
var _damage := 0.0
var _life := 0.0
var _cool := 0.0
var _on_hit: Callable
var _flying := false
var _core: MeshInstance3D
var _tail: MeshInstance3D
var _trail: GPUParticles3D
var _query := PhysicsShapeQueryParameters3D.new()


func _ready() -> void:
	var s := SphereMesh.new()
	s.radius = RADIUS
	s.height = RADIUS * 2.0
	s.radial_segments = 20
	s.rings = 10
	s.material = MaterialLibrary.material("orb")
	_core = _mesh(s)
	var halo := QuadMesh.new()
	halo.size = Vector2(1.3, 1.3)
	halo.material = MaterialLibrary.fx("fx_soft", Color(1.0, 0.27, 0.05, 0.8), false)
	_core.add_child(_mesh(halo, false))
	_tail = _mesh(_tail_mesh())
	_trail = GPUParticles3D.new()
	_trail.amount = 22
	_trail.lifetime = 0.42
	_trail.local_coords = false
	_trail.fixed_fps = 60
	_trail.emitting = false
	_trail.visibility_aabb = AABB(Vector3(-40, -40, -40), Vector3(80, 80, 80))
	_trail.process_material = _trail_material()
	var q := QuadMesh.new()
	q.size = Vector2(0.62, 0.62)
	q.material = MaterialLibrary.fx("fx_smoke", Color.WHITE, true, false)
	_trail.draw_pass_1 = q
	_trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_trail)
	var shape := SphereShape3D.new()
	shape.radius = RADIUS
	_query.shape = shape
	_query.collision_mask = MASK
	_core.visible = false
	_tail.visible = false
	set_physics_process(false)


func _mesh(m: Mesh, attach := true) -> MeshInstance3D:
	var i := MeshInstance3D.new()
	i.mesh = m
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if attach:
		add_child(i)
	return i


static var _tail_cache: ArrayMesh
static func _tail_mesh() -> ArrayMesh:
	if _tail_cache:
		return _tail_cache
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for a in 3:
		var side := Vector3(cos(a * PI / 3.0), sin(a * PI / 3.0), 0) * 0.17
		var q := [[-side, 0.0], [side, 0.0], [side * 0.15, 2.3], [-side * 0.15, 2.3]]
		for k in [0, 1, 2, 0, 2, 3]:
			var f: float = q[k][1] / 2.3
			st.set_color(Color(1.0, 0.55, 0.16, 0.85).lerp(Color(1.0, 0.06, 0.02, 0.0), f))
			st.add_vertex(q[k][0] + Vector3(0, 0, q[k][1]))
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	st.set_material(m)
	_tail_cache = st.commit()
	return _tail_cache


static var _trail_cache: ParticleProcessMaterial
static func _trail_material() -> ParticleProcessMaterial:
	if _trail_cache:
		return _trail_cache
	var p := ParticleProcessMaterial.new()
	p.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.07
	p.gravity = Vector3(0, 1.4, 0)
	p.initial_velocity_min = 0.2
	p.initial_velocity_max = 0.9
	p.spread = 180.0
	p.angle_min = -180.0
	p.angle_max = 180.0
	var c := Curve.new()
	c.add_point(Vector2(0, 0.9))
	c.add_point(Vector2(1, 0.12))
	var ct := CurveTexture.new()
	ct.curve = c
	p.scale_curve = ct
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 0.72, 0.25, 0.9))
	g.set_color(1, Color(0.5, 0.02, 0.05, 0.0))
	g.add_point(0.35, Color(1.0, 0.25, 0.05, 0.75))
	var gt := GradientTexture1D.new()
	gt.gradient = g
	p.color_ramp = gt
	_trail_cache = p
	return p


func is_free() -> bool:
	return not _flying and _cool <= 0.0


func launch(chest: Vector3, from: Vector3, dir: Vector3, speed: float, damage: float, _shooter: Node3D, on_hit: Callable) -> void:
	_vel = dir * speed
	_damage = damage
	_on_hit = on_hit
	_life = LIFE
	_flying = true
	global_transform = Transform3D(Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.98 else Vector3.RIGHT), from)
	reset_physics_interpolation()
	_core.visible = true
	_tail.visible = true
	_trail.amount_ratio = Settings.detail("particles")
	_trail.restart()
	_trail.emitting = true
	set_physics_process(true)
	# a wall between the chest and the hand means the orb bursts right there
	global_position = chest
	if _sweep(from - chest):
		return
	global_position = from
	reset_physics_interpolation()


func _physics_process(delta: float) -> void:
	if not _flying:
		_cool -= delta
		if _cool <= 0.0:
			set_physics_process(false)
		return
	_life -= delta
	_core.rotate_object_local(Vector3.RIGHT, -delta * 16.0)
	if _life <= 0.0:
		_finish()
		return
	if not _sweep(_vel * delta):
		global_position += _vel * delta


func _sweep(motion: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	_query.transform = Transform3D(Basis(), global_position)
	_query.motion = motion
	var r := space.cast_motion(_query)
	if r.is_empty() or r[1] >= 1.0:
		return false
	global_position += motion * r[1]
	_query.transform.origin = global_position
	_query.motion = Vector3.ZERO
	var target: Node = null
	for h in space.intersect_shape(_query, 4):
		if h.collider is TrainingTarget:
			target = h.collider
	if target:
		var alive: bool = target.health.is_alive()
		var dealt: float = target.hit(_damage, global_position, _vel.normalized())
		if dealt > 0.0 and _on_hit.is_valid():
			_on_hit.call(dealt, alive and not target.health.is_alive())
	Effects.instance.burst(global_position)
	Sfx.play_at("impact", global_position, -2, 0.1)
	_finish()
	return true


func _finish() -> void:
	_flying = false
	_core.visible = false
	_tail.visible = false
	_trail.emitting = false
	_cool = 0.5
