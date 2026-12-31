class_name Combat
## The one place damage is resolved. Every hit – orb, arrow, blade, wave or robot fist – goes through
## `hit()`, so shields, passives, critical hits, numbers and ultimate charge always behave the same.

const WORLD := 1
const PLAYER_LAYER := 2
const TARGET_LAYER := 4
const TEAM_BARRIER := [8, 16] ## barrier layer per team; stops only the other team's projectiles

const COLOR_NORMAL := Color("fff7f0")
const COLOR_CRIT := Color("ffd23f")
const COLOR_HEAL := Color("4dff7c")
const COLOR_SHIELD := Color("4fb4ff")
const COLOR_ELIM := Color("ff3b2e")


static func body_mask(team: int) -> int:
	return TARGET_LAYER if team == 0 else PLAYER_LAYER


static func projectile_mask(team: int) -> int:
	return WORLD | body_mask(team) | TEAM_BARRIER[1 - team]


## Living enemies of `team`.
static func enemies(tree: SceneTree, team: int) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for n: Node3D in tree.get_nodes_in_group("combatants"):
		if n.team != team and n.health.is_alive() and n.is_inside_tree():
			out.append(n)
	return out


static func enemies_near(from: Node3D, center: Vector3, radius: float, team: int) -> Array[Node3D]:
	return enemies(from.get_tree(), team).filter(func(n: Node3D) -> bool: return n.center().distance_to(center) <= radius)


static func line_of_sight(from: Node3D, a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, b, WORLD)
	return from.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## Applies damage. opts: crit, crossed_shield (projectile already passed the dome test), silent.
## Returns the damage really dealt to health or shield.
static func hit(target: Node3D, amount: float, source: Node3D, point: Vector3, opts := {}) -> float:
	if target == null or not target.health.is_alive() or amount <= 0.0:
		return 0.0
	var from: Vector3 = source.global_position if is_instance_valid(source) else point
	if not opts.get("crossed_shield", false):
		for dome: AbsoluteShieldDome in target.get_tree().get_nodes_in_group("domes"):
			if dome.team == target.team and dome.protects(target.center()) and not dome.contains(from + Vector3.UP):
				dome.absorb(amount, dome.surface_point(from))
				return 0.0
	var live_source := is_instance_valid(source)
	if live_source and source.has_method("outgoing_damage"):
		amount = source.outgoing_damage(amount, target)
	var h: HealthComponent = target.health
	var shielded := h.shield > 0.0
	var dealt := h.take_damage(amount, from)
	if dealt <= 0.0:
		return 0.0
	var dead := not h.is_alive()
	var crit: bool = opts.get("crit", false)
	if target.has_method("on_hit"):
		target.on_hit(dealt, point)
	if live_source and source.team == 0 and Effects.instance:
		var c := COLOR_ELIM if dead else (COLOR_SHIELD if shielded else (COLOR_CRIT if crit else COLOR_NORMAL))
		Effects.instance.number(point + Vector3.UP * 0.3, str(roundi(dealt)) + ("!" if crit else ""), c, crit or dead)
	if live_source and source.has_method("on_dealt"):
		source.on_dealt(dealt, target, dead, crit)
	return dealt


static func heal(target: Node3D, amount: float, show := true) -> float:
	var done: float = target.health.heal(amount)
	if show and done >= 1.0 and Effects.instance:
		Effects.instance.number(target.center() + Vector3.UP * 0.9, "+%d" % roundi(done), COLOR_HEAL, false)
	return done
