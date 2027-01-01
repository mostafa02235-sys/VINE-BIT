class_name Projectile
extends Node3D
## Pooled projectile for every hero and robot. Sweeps a sphere each physics step (never tunnels),
## and handles gravity, piercing, ricochets, headshots, shield domes and deflection.

const LOOKS := {
	"orb": {"color": Color(1.0, 0.27, 0.05), "halo": 1.3, "tail": 2.3, "width": 0.17, "smoke": true},
	"shadow_orb": {"color": Color(0.95, 0.02, 0.04), "halo": 1.7, "tail": 3.2, "width": 0.22, "smoke": true},
	"heavy_orb": {"color": Color(1.0, 0.32, 0.05), "halo": 2.6, "tail": 3.4, "width": 0.34, "smoke": true},
	"arrow": {"color": Color(0.22, 1.0, 0.40), "halo": 0.5, "tail": 3.6, "width": 0.05},
	"grapple": {"color": Color(0.35, 1.0, 0.5), "halo": 0.7, "tail": 1.6, "width": 0.05},
	"scan_arrow": {"color": Color(0.40, 1.0, 0.85), "halo": 1.0, "tail": 3.0, "width": 0.08},
	"bolt": {"color": Color(1.0, 0.25, 0.62), "halo": 0.9, "tail": 1.5, "width": 0.09},
	"blade": {"color": Color(0.62, 0.22, 1.0), "halo": 0.0, "tail": 0.0, "width": 0.0},
	"enemy_bolt": {"color": Color(1.0, 0.55, 0.10), "halo": 1.1, "tail": 1.8, "width": 0.11},
}

var kind := "orb"
var team := 0
var source: Node3D
var velocity := Vector3.ZERO
var damage := 0.0
var _cfg := {}
var _life := 0.0
var _left := 0.0 ## metres of range left
var _cool := 0.0
var _flying := false
var _radius := 0.15
var _pierce := 0
var _bounces := 0
var _wet := false
var _homing: Node3D
var _last_target: Node3D
var _core := Node3D.new()
var _trail: GPUParticles3D
var _query := PhysicsShapeQueryParameters3D.new()
var _shape := SphereShape3D.new()


func _init(k := "orb") -> void:
	kind = k


func _ready() -> void:
	var look: Dictionary = LOOKS[kind]
	add_child(_core)
	_build_core(look)
	if look.halo > 0.0:
		var q := QuadMesh.new()
		q.size = Vector2.ONE * float(look.halo)
		q.material = MaterialLibrary.fx("fx_soft", Color(look.color, 0.85), false)
		_part(q)
	if look.tail > 0.0:
		_part(_tail_mesh(look.color, look.tail, look.width))
	if look.get("smoke", false):
		_trail = _smoke(look.color)
		add_child(_trail)
	_query.shape = _shape
	_core.visible = false
	set_physics_process(false)


func _part(m: Mesh) -> MeshInstance3D:
	var i := MeshInstance3D.new()
	i.mesh = m
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_core.add_child(i)
	return i


func _build_core(look: Dictionary) -> void:
	match kind:
		"orb", "heavy_orb", "shadow_orb":
			var s := SphereMesh.new()
			s.radius = {"orb": 0.17, "heavy_orb": 0.34, "shadow_orb": 0.2}[kind]
			s.height = s.radius * 2.0
			s.radial_segments = 20
			s.rings = 10
			s.material = MaterialLibrary.material("orb")
			_part(s)
		"arrow", "scan_arrow", "grapple":
			var shaft := CylinderMesh.new()
			shaft.top_radius = 0.012
			shaft.bottom_radius = 0.012
			shaft.height = 0.85
			shaft.radial_segments = 6
			shaft.material = MaterialLibrary.glow(look.color, 2.0)
			_part(shaft).rotation.x = PI / 2
			var tip := CylinderMesh.new()
			tip.top_radius = 0.0
			tip.bottom_radius = 0.045 if kind == "arrow" else 0.075
			tip.height = 0.16
			tip.radial_segments = 6 if kind == "arrow" else 4
			tip.material = MaterialLibrary.glow(look.color.lightened(0.3), 2.4)
			var t := _part(tip)
			t.rotation.x = -PI / 2
			t.position.z = -0.48
		"bolt", "enemy_bolt":
			var c := CapsuleMesh.new()
			c.radius = 0.065
			c.height = 0.46
			c.radial_segments = 10
			c.rings = 3
			c.material = MaterialLibrary.glow(look.color.lightened(0.35), 2.6)
			_part(c).rotation.x = PI / 2
		"blade":
			_part(crescent(1.35, look.color))


static var _crescents := {}
## Flying sword wave: a double-sided crescent that fades towards the back.
static func crescent(r: float, color: Color) -> ArrayMesh:
	if _crescents.has(r):
		return _crescents[r]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 18
	for i in n:
		for k: Array in [[i, 0], [i + 1, 0], [i + 1, 1], [i, 0], [i + 1, 1], [i, 1]]:
			var a := lerpf(-1.25, 1.25, float(k[0]) / n)
			var thick := cos(a / 1.25 * PI * 0.5)
			var inner: bool = k[1] == 1
			st.set_color(Color(color.r, color.g, color.b, 0.0) if inner else Color(color.lightened(0.45), 0.95))
			var rr := r - (0.85 * thick * r * 0.7 if inner else 0.0)
			st.add_vertex(Vector3(sin(a) * r * 1.05 if not inner else sin(a) * r * 0.9, 0, -cos(a) * rr + r * 0.45))
	st.set_material(MaterialLibrary.vertex_glow())
	_crescents[r] = st.commit()
	return _crescents[r]


static var _tails := {}
static func _tail_mesh(color: Color, length: float, width: float) -> ArrayMesh:
	var key := [color, length, width]
	if _tails.has(key):
		return _tails[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for a in 3:
		var side := Vector3(cos(a * PI / 3.0), sin(a * PI / 3.0), 0) * width
		var q := [[-side, 0.0], [side, 0.0], [side * 0.15, length], [-side * 0.15, length]]
		for k in [0, 1, 2, 0, 2, 3]:
			var f: float = q[k][1] / length
			st.set_color(Color(color.lightened(0.35), 0.85).lerp(Color(color, 0.0), f))
			st.add_vertex(q[k][0] + Vector3(0, 0, q[k][1]))
	st.set_material(MaterialLibrary.vertex_glow())
	_tails[key] = st.commit()
	return _tails[key]


static var _smokes := {}
func _smoke(color: Color) -> GPUParticles3D:
	var g := GPUParticles3D.new()
	g.amount = 22
	g.lifetime = 0.42
	g.local_coords = false
	g.fixed_fps = 60
	g.emitting = false
	g.visibility_aabb = AABB(Vector3(-40, -40, -40), Vector3(80, 80, 80))
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not _smokes.has(kind):
		var p := ParticleProcessMaterial.new()
		p.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		p.emission_sphere_radius = 0.07
		p.gravity = Vector3(0, 1.4, 0)
		p.initial_velocity_min = 0.2
		p.initial_velocity_max = 0.9
		p.spread = 180.0
		p.angle_min = -180.0
		p.angle_max = 180.0
		p.scale_min = 0.8
		p.scale_max = 1.8 if kind == "heavy_orb" else 1.1
		var c := Curve.new()
		c.add_point(Vector2(0, 0.9))
		c.add_point(Vector2(1, 0.12))
		var ct := CurveTexture.new()
		ct.curve = c
		p.scale_curve = ct
		var gr := Gradient.new()
		gr.set_color(0, Color(1.0, 0.72, 0.25, 0.9) if kind != "shadow_orb" else Color(0.9, 0.05, 0.05, 0.9))
		gr.set_color(1, Color(0.5, 0.02, 0.05, 0.0) if kind != "shadow_orb" else Color(0.02, 0.0, 0.02, 0.0))
		gr.add_point(0.35, Color(color, 0.75) if kind != "shadow_orb" else Color(0.05, 0.0, 0.02, 0.85))
		var gt := GradientTexture1D.new()
		gt.gradient = gr
		p.color_ramp = gt
		_smokes[kind] = p
	g.process_material = _smokes[kind]
	var q := QuadMesh.new()
	q.size = Vector2(0.62, 0.62)
	q.material = MaterialLibrary.fx("fx_smoke", Color.WHITE, true, false)
	g.draw_pass_1 = q
	return g


func is_free() -> bool:
	return not _flying and _cool <= 0.0


## cfg: damage, speed, gravity, radius, range, pierce, bounces, bounce_range, head_multiplier,
## roll, world_only, on_world(point, normal), on_target(node, point), on_miss().
func launch(shooter: Node3D, owner_team: int, from: Vector3, dir: Vector3, cfg: Dictionary, chest := Vector3.INF) -> void:
	_cfg = cfg
	source = shooter
	team = owner_team
	damage = cfg.get("damage", 0.0)
	velocity = dir * float(cfg.speed)
	_radius = cfg.get("radius", 0.17)
	_left = cfg.get("range", 180.0)
	_pierce = cfg.get("pierce", 0)
	_bounces = cfg.get("bounces", 0)
	_homing = null
	_wet = false
	_last_target = null
	_life = 5.0
	_flying = true
	_shape.radius = _radius
	_query.collision_mask = Combat.WORLD if cfg.get("world_only", false) else Combat.projectile_mask(team)
	_query.exclude = [shooter.get_rid()] if shooter is CollisionObject3D else []
	global_position = from
	_face()
	reset_physics_interpolation()
	_core.visible = true
	if _trail:
		_trail.amount_ratio = Settings.detail("particles")
		_trail.restart()
		_trail.emitting = true
	set_physics_process(true)
	# a wall between chest and hand: burst right there instead of shooting through it
	if chest != Vector3.INF:
		global_position = chest
		if _advance(from - chest):
			return
		global_position = from
		reset_physics_interpolation()


func _face() -> void:
	var d := velocity.normalized()
	if d.length_squared() > 0.5:
		global_basis = Basis.looking_at(d, Vector3.UP if absf(d.y) < 0.98 else Vector3.RIGHT).rotated(d, float(_cfg.get("roll", 0.0)))


func _physics_process(delta: float) -> void:
	if not _flying:
		_cool -= delta
		if _cool <= 0.0:
			set_physics_process(false)
		return
	_life -= delta
	if _homing:
		if is_instance_valid(_homing) and _homing.health.is_alive():
			velocity = (_homing.center() - global_position).normalized() * velocity.length()
		else:
			_homing = null
	velocity.y -= float(_cfg.get("gravity", 0.0)) * delta
	_face()
	if kind.ends_with("orb"):
		_core.get_child(0).rotate_object_local(Vector3.RIGHT, -delta * 16.0)
	var step := velocity * delta
	_left -= step.length()
	var start := global_position
	if _advance(step):
		return
	global_position = start + step
	if not _wet and Effects.instance.in_water(global_position):
		_wet = true
		Effects.instance.surface_impact(Vector3(global_position.x, Effects.instance.water.end.y, global_position.z), Vector3.UP, "water", 1.0)
	if _life <= 0.0 or _left <= 0.0:
		_notify("on_miss")
		Effects.instance.burst(global_position, LOOKS[kind].color, 0.5)
		_finish()


## Moves up to `motion`; returns true when the projectile was consumed (or redirected) this step.
func _advance(motion: Vector3) -> bool:
	var a := global_position
	if not _cfg.get("world_only", false):
		for dome: AbsoluteShieldDome in get_tree().get_nodes_in_group("domes"):
			if dome.team != team:
				var p := dome.crossing(a, a + motion)
				if p != Vector3.INF:
					global_position = p
					dome.absorb(damage, p)
					Combat.blocked(dome.owner_hero, damage)
					_impact(p)
					_finish()
					return true
	var space := get_world_3d().direct_space_state
	_query.transform = Transform3D(Basis(), a)
	_query.motion = motion
	var r := space.cast_motion(_query)
	if r.is_empty() or r[1] >= 1.0:
		return false
	global_position = a + motion * r[1]
	_query.transform.origin = global_position
	_query.motion = Vector3.ZERO
	var target: Node3D = null
	var friends: Array[RID] = []
	for h in space.intersect_shape(_query, 6):
		if h.collider is EnergyBarrier:
			if h.collider.team == team:
				friends.append(h.collider.get_rid())
				continue
			Combat.blocked(h.collider.owner_hero, damage)
			h.collider.absorb(damage, global_position)
			_impact(global_position)
			_finish()
			return true
		if h.collider.is_in_group("combatants"):
			if Combat.hostile(team, source if is_instance_valid(source) else null, h.collider):
				target = h.collider
			else:
				friends.append(h.collider.get_rid())
	if target == null and not friends.is_empty():
		# own side: fly on as if nobody stood there
		var ex := _query.exclude
		ex.append_array(friends)
		_query.exclude = ex
		return _advance(motion * (1.0 - r[1]))
	if target:
		if _hit_target(target):
			return true
		return _advance(motion * (1.0 - r[1])) # went through: check the rest of this step too
	_hit_world(motion)
	return true


func _hit_world(motion: Vector3) -> void:
	var n := -motion.normalized()
	var q := PhysicsRayQueryParameters3D.create(global_position + n * 0.4, global_position - n * (_radius + 0.6), Combat.WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit:
		n = hit.normal
	var p: Vector3 = hit.position if hit else global_position
	_impact(p)
	Effects.instance.surface_impact(p, n, Effects.instance.kind_of(hit.collider if hit else null, p), 1.5 if kind == "heavy_orb" else (1.0 if kind.ends_with("orb") else 0.75))
	_notify("on_world", [p, n])
	_finish()


func _hit_target(target: Node3D) -> bool:
	var at := global_position
	if target.has_method("try_deflect") and target.try_deflect(self):
		return true
	var head: bool = target.has_method("is_head") and target.is_head(at)
	var mult: float = _cfg.get("head_multiplier", 1.0) if head else 1.0
	if damage > 0.0:
		Combat.hit(target, damage * mult, source, at, {"crit": head and mult > 1.0, "head": head, "crossed_shield": true, "primary": kind in ["orb", "shadow_orb", "bolt", "arrow", "blade"]})
	_impact(at)
	_notify("on_target", [target, at])
	if _bounces > 0:
		_bounces -= 1
		_last_target = target
		var next := _next_bounce(at)
		if next:
			_homing = next
			velocity = (next.center() - at).normalized() * velocity.length()
			_query.exclude = [target.get_rid()]
			_life = 2.0
			_left = 60.0
			Sfx.play_at("ricochet", at, -4, 0.1)
			return true
	elif _pierce > 0:
		_pierce -= 1
		var ex := _query.exclude
		ex.append(target.get_rid())
		_query.exclude = ex
		return false
	_finish()
	return true


func _next_bounce(at: Vector3) -> Node3D:
	var best: Node3D = null
	var best_d: float = _cfg.get("bounce_range", 14.0)
	for e in Combat.enemies(get_tree(), team):
		if e == _last_target:
			continue
		var d: float = e.center().distance_to(at)
		if d < best_d and Combat.line_of_sight(self, at, e.center()):
			best = e
			best_d = d
	return best


## Turned around by RAVEN: new owner, new direction, reduced damage.
func reflect(new_source: Node3D, dir: Vector3, factor: float) -> void:
	source = new_source
	team = new_source.team
	damage *= factor
	velocity = dir * velocity.length()
	_cfg = _cfg.duplicate()
	for k in ["on_target", "on_world", "on_miss", "gravity"]:
		_cfg.erase(k)
	_query.collision_mask = Combat.projectile_mask(team)
	_query.exclude = [new_source.get_rid()]
	_life = 4.0
	_left = 120.0
	_face()


## The ability that fired may be gone by now (hero switch, scene change).
func _notify(key: String, args := []) -> void:
	var f: Callable = _cfg.get(key, Callable())
	if f.is_valid():
		f.callv(args)


func _impact(at: Vector3) -> void:
	Effects.instance.burst(at, LOOKS[kind].color, 1.6 if kind == "heavy_orb" else (0.6 if kind in ["arrow", "bolt", "enemy_bolt"] else 1.0))
	Sfx.play_at("impact" if kind.ends_with("orb") else "impact_light", at, -3, 0.1)


func _finish() -> void:
	_flying = false
	_core.visible = false
	source = null
	_cfg = {}
	if _trail:
		_trail.emitting = false
	_cool = 0.5
