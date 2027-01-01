class_name AIDirector
extends Node
## Runs every bot of a match inside a fixed budget: staggered decisions, a limited number of rays and
## route searches per tick, shared lists of who is alive. Bots never run their own _process.
## Nothing here touches the screen, so a server can run the same class.

const DIR := "res://maps/vine_arena/"

var bots: Array[AIController] = []
var teams := {} ## team number -> AITeamCoordinator
var cover := AICoverSystem.new()
var vantage: Array[Vector4] = [] ## x, y, z, view share
var spawns: Array[Vector3] = []
var areas: Array = [] ## [name, position]
var active := false
var viewer: Node3D ## local player: bots far from the camera think less often
var rays_per_tick := 44
var paths_per_tick := 2
var thinks_per_tick := 4
var clock := 0.0
var stats := {"stuck": 0, "rerouted": 0, "gave_up": 0, "unreachable": 0, "paths": 0, "rays": 0, "ticks": 0, "usec": 0, "worst": 0, "thinks": 0, "think_usec": 0}
var last_usec := 0
var _map: RID
var _region: RID
var _links: Array[RID] = []
var _rays := 0
var _queue: Array = []
var _alive: Array[Node3D] = []
var _ray := PhysicsRayQueryParameters3D.new()
var _round := 0


func _ready() -> void:
	process_physics_priority = -20 # decisions first, then the heroes move
	NoiseBus.listener = self
	_ray.collision_mask = Combat.WORLD
	_map = NavigationServer3D.map_create()
	NavigationServer3D.map_set_cell_size(_map, 0.25)
	NavigationServer3D.map_set_cell_height(_map, 0.2)
	NavigationServer3D.map_set_link_connection_radius(_map, 0.6)
	NavigationServer3D.map_set_use_async_iterations(_map, false)
	NavigationServer3D.map_set_active(_map, true)
	_region = NavigationServer3D.region_create()
	NavigationServer3D.region_set_use_async_iterations(_region, false)
	NavigationServer3D.region_set_map(_region, _map)
	NavigationServer3D.region_set_navigation_mesh(_region, load(DIR + "navmesh.res"))
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "tactics.json"))
	for l: Array in d.links:
		var r := NavigationServer3D.link_create()
		NavigationServer3D.link_set_map(r, _map)
		NavigationServer3D.link_set_start_position(r, _v(l[0]))
		NavigationServer3D.link_set_end_position(r, _v(l[1]))
		NavigationServer3D.link_set_bidirectional(r, l[2])
		NavigationServer3D.link_set_enter_cost(r, 3.0)
		_links.append(r)
	cover.setup(d.covers)
	for v: Array in d.vantage:
		vantage.append(Vector4(v[0], v[1], v[2], v[3]))
	for s: Array in d.spawns:
		spawns.append(_v(s))
	for a: Array in d.areas:
		if a[2]:
			areas.append([a[0], _v(a[1])])


static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


func ready_to_navigate() -> bool:
	return NavigationServer3D.map_get_iteration_id(_map) > 0


func _exit_tree() -> void:
	if NoiseBus.listener == self:
		NoiseBus.listener = null
	for b in bots:
		b.dispose()
	bots.clear()
	_queue.clear()
	for t: AITeamCoordinator in teams.values():
		t.members.clear()
	teams.clear()
	for l in _links:
		NavigationServer3D.free_rid(l)
	NavigationServer3D.free_rid(_region)
	NavigationServer3D.free_rid(_map)


func team(number: int) -> AITeamCoordinator:
	if not teams.has(number):
		teams[number] = AITeamCoordinator.new(self, number)
	return teams[number]


func add_bot(hero: Player, difficulty: float, personality: AIPersonality, rng_seed: int) -> AIController:
	var c := AIController.new()
	c.setup(self, hero, AIDifficulty.make(difficulty), personality, rng_seed)
	bots.append(c)
	return c


# ------------------------------------------------------------------ main loop
func _physics_process(delta: float) -> void:
	clock += delta
	var start := Time.get_ticks_usec()
	_alive.clear()
	for n: Node3D in get_tree().get_nodes_in_group("combatants"):
		if n.health.is_alive():
			_alive.append(n)
	_rays = rays_per_tick
	_serve_paths()
	if active:
		for t: AITeamCoordinator in teams.values():
			t.update(delta)
	var thought := 0
	var count := bots.size()
	for i in count:
		var b := bots[(i + _round) % count]
		if active:
			b.look_around()
		if active and b.due() and thought < thinks_per_tick:
			var t0 := Time.get_ticks_usec()
			b.think()
			thought += 1
			var took := Time.get_ticks_usec() - t0
			b.cost = lerpf(b.cost, took, 0.1)
			stats.thinks += 1
			stats.think_usec += took
	_round = (_round + maxi(thought, 1)) % maxi(count, 1)
	for b in bots:
		b.drive(delta, active)
	last_usec = Time.get_ticks_usec() - start
	stats.ticks += 1
	stats.usec += last_usec
	stats.worst = maxi(stats.worst, last_usec)


## Share of full thinking speed for a bot: 1 near the action, less when far away and idle.
func urgency(b: AIController) -> float:
	if b.targets.current or viewer == null:
		return 1.0
	return 0.55 if b.hero.global_position.distance_to(viewer.global_position) > 60.0 else 0.85


# ------------------------------------------------------------------ shared queries
func take_rays(n: int) -> bool:
	if _rays < n:
		return false
	_rays -= n
	stats.rays += n
	return true


func clear_line(a: Vector3, b: Vector3) -> bool:
	_ray.from = a
	_ray.to = b
	return get_viewport().find_world_3d().direct_space_state.intersect_ray(_ray).is_empty()


func enemies_of(number: int) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for n in _alive:
		if n.team != number:
			out.append(n)
	return out


func allies_of(hero: Node3D) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for n in _alive:
		if n.team == hero.team and n != hero:
			out.append(n)
	return out


func near(at: Vector3, radius: float) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for n in _alive:
		if n.global_position.distance_squared_to(at) < radius * radius:
			out.append(n)
	return out


func on_noise(source: Node3D, at: Vector3, kind: String, radius: float) -> void:
	if not active or not is_instance_valid(source) or source.get("team") == null:
		return
	for b in bots:
		if b.hero.team == source.team or not b.hero.health.is_alive():
			continue
		var d := b.hero.global_position.distance_to(at)
		if d < radius * b.difficulty.hearing:
			b.senses.hear(source, at, kind, d)


func snap(p: Vector3) -> Vector3:
	return NavigationServer3D.map_get_closest_point(_map, p)


## Is a point close to walkable ground on the same level? Used for sidesteps.
func walkable(from: Vector3, to: Vector3) -> Vector3:
	var s := snap(to)
	if AINavigation.flat(s - to) > 0.5 or absf(s.y - from.y) > 1.3:
		return Vector3.INF
	if not take_rays(1) or not clear_line(from + Vector3.UP * 0.7, s + Vector3.UP * 0.7):
		return Vector3.INF
	return s


## A low obstacle in front with free space above it: jumping gets the hero over.
func hop_helps(hero: Player, dir: Vector3) -> bool:
	if dir == Vector3.ZERO:
		return false
	var a := hero.global_position
	return not clear_line(a + Vector3.UP * 0.5, a + Vector3.UP * 0.5 + dir * 1.1) and clear_line(a + Vector3.UP * 1.45, a + Vector3.UP * 1.45 + dir * 1.6)


# ------------------------------------------------------------------ route searches, a few per tick
func request_path(b: AIController, from: Vector3, to: Vector3, via: Array[Vector3] = []) -> void:
	for q: Array in _queue:
		if q[0] == b:
			q[1] = from
			q[2] = to
			q[3] = via
			return
	_queue.append([b, from, to, via])


func _serve_paths() -> void:
	for i in mini(paths_per_tick, _queue.size()):
		var q: Array = _queue.pop_front()
		if not ready_to_navigate():
			_queue.append(q)
			return
		stats.paths += 1
		var flags: Array[bool] = []
		var pts := PackedVector3Array()
		if not (q[3] as Array).is_empty():
			var at: Vector3 = q[1]
			for stop: Vector3 in q[3] + [q[2]]:
				var part_flags: Array[bool] = []
				var part := find_path(at, stop, part_flags)
				if part.size() > 1:
					pts.append_array(part)
					flags.append_array(part_flags)
					at = part[-1]
		if pts.size() < 2:
			flags.clear()
			pts = find_path(q[1], q[2], flags)
		(q[0] as AIController).nav.set_path(pts, flags)


## Fills `flags[i]` with true when the segment from point i to i+1 is a jump or drop link.
func find_path(from: Vector3, to: Vector3, flags: Array[bool]) -> PackedVector3Array:
	var q := NavigationPathQueryParameters3D.new()
	q.map = _map
	q.start_position = from
	q.target_position = to
	q.metadata_flags = NavigationPathQueryParameters3D.PATH_METADATA_INCLUDE_TYPES
	q.simplify_path = true
	q.simplify_epsilon = 0.15
	var r := NavigationPathQueryResult3D.new()
	NavigationServer3D.query_path(q, r)
	var p := r.path
	var types := r.path_types
	flags.clear()
	for i in p.size():
		flags.append(i < types.size() - 1 and types[i] == NavigationPathQueryResult3D.PATH_SEGMENT_TYPE_LINK and types[i + 1] == NavigationPathQueryResult3D.PATH_SEGMENT_TYPE_LINK)
	return p


func path_length(from: Vector3, to: Vector3) -> float:
	var f: Array[bool] = []
	var p := find_path(from, to, f)
	if p.size() < 2 or p[-1].distance_to(to) > 2.5:
		return INF
	var l := 0.0
	for i in p.size() - 1:
		l += p[i].distance_to(p[i + 1])
	return l


## Milliseconds per physics tick spent on all bots together.
func average_ms() -> float:
	return stats.usec / 1000.0 / maxf(stats.ticks, 1.0)
