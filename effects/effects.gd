class_name Effects
extends Node3D
## Per-map effect hub. Every short-lived object is pooled here and freed with the map.

static var instance: Effects
const POOL := {"orb": 12, "shadow_orb": 12, "heavy_orb": 2, "arrow": 6, "grapple": 2, "scan_arrow": 2, "bolt": 14, "blade": 8, "enemy_bolt": 14}

var _projectiles := {}
var _bursts := ObjectPool.new()
var _numbers := ObjectPool.new()
var _rings := ObjectPool.new()
var _domes := ObjectPool.new()
var _flames := ObjectPool.new()
var _debris := ObjectPool.new()
var _marks := ObjectPool.new()
var _motes := ObjectPool.new()
var _shards := ObjectPool.new()
## Set by the map: where the water is, and which ground material lies at a point.
var water := AABB()
var ground_kind := Callable()


func _enter_tree() -> void:
	instance = self


func _exit_tree() -> void:
	if instance == self:
		instance = null


func _ready() -> void:
	for p: Node in [_bursts, _numbers, _rings, _domes, _flames, _debris, _marks, _motes, _shards]:
		add_child(p)
	_bursts.fill(14, func() -> Node3D: return ImpactBurst.new())
	_numbers.fill(18, func() -> Node3D: return DamageNumber.new())
	_rings.fill(5, func() -> Node3D: return EnergyRing.new(false))
	_domes.fill(2, func() -> Node3D: return EnergyRing.new(true))
	_debris.fill(14, func() -> Node3D: return SurfaceImpact.new())
	_marks.fill(24, func() -> Node3D: return ImpactMark.new())
	_motes.fill(4, func() -> Node3D: return Motes.new(false))
	_shards.fill(2, func() -> Node3D: return Motes.new(true))
	_flames.fill(16, func() -> Node3D: return FlamePatch.new())


## Projectile pools are created the first time a kind is used.
func projectile(kind: String, source: Node3D, team: int, from: Vector3, dir: Vector3, cfg: Dictionary, chest := Vector3.INF) -> Projectile:
	if not _projectiles.has(kind):
		var pool := ObjectPool.new()
		add_child(pool)
		pool.fill(POOL.get(kind, 6), func() -> Node3D: return Projectile.new(kind))
		_projectiles[kind] = pool
	var p: Projectile = _projectiles[kind].take()
	p.launch(source, team, from, dir, cfg, chest)
	return p


func burst(pos: Vector3, color := Color(1, 0.35, 0.1), size := 1.0) -> void:
	(_bursts.take() as ImpactBurst).play(pos, color, size)


func number(pos: Vector3, text: String, color := Combat.COLOR_NORMAL, strong := false) -> void:
	(_numbers.take() as DamageNumber).play(pos, text, color, strong)


func ring(pos: Vector3, color: Color, radius: float, time: float) -> void:
	(_rings.take() as EnergyRing).play(pos, color, radius, time)


func dome(pos: Vector3, color: Color, radius: float, time: float) -> void:
	(_domes.take() as EnergyRing).play(pos, color, radius, time)


func flame(pos: Vector3) -> void:
	(_flames.take() as FlamePatch).play(pos)


## Material under a ray: "metal", "concrete", "grass", "dirt" or "water".
func surface_at(from: Vector3, dir: Vector3, length: float) -> String:
	if in_water(from + dir * length) and dir.y < 0.0:
		return "water"
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + dir * length, Combat.WORLD))
	return kind_of(hit.collider, hit.position) if hit else "concrete"


func kind_of(body: Object, at: Vector3) -> String:
	if body and body.has_meta("surface"):
		var k: String = body.get_meta("surface")
		return ground_kind.call(at) if k == "ground" and ground_kind.is_valid() else k
	return "concrete"


func in_water(p: Vector3) -> bool:
	return water.size.y > 0.0 and water.has_point(p)


## Debris plus wall mark, matched to the surface that was hit.
func surface_impact(at: Vector3, normal: Vector3, kind: String, size := 1.0, mark := true) -> void:
	(_debris.take() as SurfaceImpact).play(at, normal, kind, size)
	if kind == "water":
		ring(at - Vector3.UP * 0.2, Color(0.8, 0.98, 1.0), 1.5 * size, 0.7)
	elif mark and kind in ["metal", "concrete"] and not Settings.get_value("reduced_effects"):
		(_marks.take() as ImpactMark).play(at, normal, kind == "concrete", 0.55 * size)


## Puff under the feet: steps, slides and landings.
func dust(at: Vector3, size: float, kind: String) -> void:
	(_debris.take() as SurfaceImpact).play(at, Vector3.UP, kind, size, kind in ["water", "grass"] and size > 0.55)


func motes(at: Vector3, color: Color, size := 1.0) -> void:
	(_motes.take() as Motes).play(at, color, size)


func shards(at: Vector3, color: Color, radius: float) -> void:
	(_shards.take() as Motes).play(at, color, radius)


## Thin glowing line between two moving points; the caller owns and frees it.
func rope(color: Color) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = 0.022
	c.bottom_radius = 0.022
	c.height = 1.0
	c.radial_segments = 6
	c.material = MaterialLibrary.glow(color, 2.4)
	var m := MeshInstance3D.new()
	m.mesh = c
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(m)
	return m


static func stretch(m: Node3D, a: Vector3, b: Vector3) -> void:
	var d := b - a
	if d.length() < 0.01:
		return
	var y := d.normalized()
	var x := y.cross(Vector3.UP if absf(y.y) < 0.95 else Vector3.RIGHT).normalized()
	m.global_transform = Transform3D(Basis(x, d, x.cross(y)), (a + b) * 0.5)
