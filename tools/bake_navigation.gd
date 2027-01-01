extends Node
## Bakes everything bots need to know about VINE ARENA from the map's own collision shapes:
##   navmesh.res      walkable surface (Godot NavigationMesh)
##   tactics.json     jump and drop links, cover points, high vantage points, spawn points, areas
## Run after every change of layout.json:
##   godot --headless --path . res://tools/bake_navigation.tscn

const DIR := "res://maps/vine_arena/"
const CENTER := Vector3(0, 0, -2)
const PLAY_RADIUS := 88.0
const MAX_DROP := 6.5
const AREAS := [["Plaza", 0, 0], ["Main street", 0, 46], ["Centre front", 0, -43], ["Training Centre", 0, -58], ["Hangar", -72, -6], ["Hangar yard", -48, -4], ["Sky deck", 52, -22], ["Sky deck yard", 34, -14], ["Lab", 30, 62], ["Container yard", 66, 51], ["Towers", 30, 27], ["West field", -36, 36], ["South slope", 36, -52], ["Back road", -34, -48], ["East road", 78, 4]]

var map: RID
var space: PhysicsDirectSpaceState3D
var nav: NavigationMesh
var _arena: Node3D


func _ready() -> void:
	GameState.match_config = null
	_arena = (load(Router.ARENA) as PackedScene).instantiate()
	add_child(_arena)
	while not _arena.is_built():
		await get_tree().process_frame
	await get_tree().physics_frame
	await get_tree().physics_frame
	space = _arena.get_world_3d().direct_space_state
	nav = NavigationMesh.new()
	nav.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nav.geometry_collision_mask = Combat.WORLD
	nav.cell_size = 0.25
	nav.cell_height = 0.2
	nav.agent_radius = 0.5
	nav.agent_height = 2.0
	nav.agent_max_climb = 0.4
	nav.agent_max_slope = 44.0
	nav.edge_max_error = 1.1
	nav.edge_max_length = 12.0
	nav.region_min_size = 20.0
	nav.filter_baking_aabb = AABB(Vector3(-139, -8, -139), Vector3(278, 60, 278))
	var src := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nav, src, _arena)
	var t := Time.get_ticks_msec()
	NavigationServer3D.bake_from_source_geometry_data(nav, src)
	print("navmesh: %d polygons, %d vertices, %d ms" % [nav.get_polygon_count(), nav.vertices.size(), Time.get_ticks_msec() - t])
	map = NavigationServer3D.map_create()
	NavigationServer3D.map_set_cell_size(map, 0.25)
	NavigationServer3D.map_set_cell_height(map, 0.2)
	NavigationServer3D.map_set_use_async_iterations(map, false)
	NavigationServer3D.map_set_active(map, true)
	var region := NavigationServer3D.region_create()
	NavigationServer3D.region_set_use_async_iterations(region, false)
	NavigationServer3D.region_set_map(region, map)
	NavigationServer3D.region_set_navigation_mesh(region, nav)
	while NavigationServer3D.map_get_iteration_id(map) == 0:
		await get_tree().physics_frame
	await get_tree().physics_frame
	var links := _links()
	for l: Array in links:
		var r := NavigationServer3D.link_create()
		NavigationServer3D.link_set_map(r, map)
		NavigationServer3D.link_set_start_position(r, _v(l[0]))
		NavigationServer3D.link_set_end_position(r, _v(l[1]))
		NavigationServer3D.link_set_bidirectional(r, l[2])
	NavigationServer3D.map_set_link_connection_radius(map, 0.6)
	var before := NavigationServer3D.map_get_iteration_id(map)
	for i in 30:
		await get_tree().physics_frame
	print("map iterations ", before, " -> ", NavigationServer3D.map_get_iteration_id(map))
	var data := {"layout_md5": FileAccess.get_md5(DIR + "layout.json"), "center": _a(CENTER), "radius": PLAY_RADIUS, "links": links}
	var grid := _grid()
	data.covers = _covers(grid)
	data.vantage = _vantage(grid)
	data.spawns = _spawns(grid)
	data.areas = []
	for a: Array in AREAS:
		var p := _snap(Vector3(a[1], _arena.height_at(a[1], a[2]) + 0.5, a[2]))
		data.areas.append([a[0], _a(p), _reachable(p)])
	ResourceSaver.save(nav, DIR + "navmesh.res", ResourceSaver.FLAG_COMPRESS)
	var f := FileAccess.open(DIR + "tactics.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(data, "", false))
	f.close()
	print("links %d  covers %d  vantage %d  spawns %d  areas %s" % [links.size(), data.covers.size(), data.vantage.size(), data.spawns.size(), data.areas])
	get_tree().quit()


func _a(p: Vector3) -> Array:
	return [snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01)]


func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


func _snap(p: Vector3) -> Vector3:
	return NavigationServer3D.map_get_closest_point(map, p)


func _path_length(a: Vector3, b: Vector3) -> float:
	var p := NavigationServer3D.map_get_path(map, a, b, true)
	if p.is_empty() or p[-1].distance_to(b) > 1.0:
		return INF
	var l := 0.0
	for i in p.size() - 1:
		l += p[i].distance_to(p[i + 1])
	return l


func _reachable(p: Vector3) -> bool:
	return _path_length(_snap(Vector3(0, 0.5, 30)), p) < INF and _path_length(p, _snap(Vector3(0, 0.5, 30))) < INF


func _ray(a: Vector3, b: Vector3) -> Dictionary:
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, Combat.WORLD))


## Free corridor for a body of 0.34 m radius between two points.
func _clear(a: Vector3, b: Vector3) -> bool:
	var s := SphereShape3D.new()
	s.radius = 0.34
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = s
	q.collision_mask = Combat.WORLD
	for h: float in [0.45, 1.0, 1.55]:
		q.transform = Transform3D(Basis(), a + Vector3.UP * h)
		q.motion = b - a
		if space.cast_motion(q)[1] < 1.0:
			return false
	return true


## Walks along the border of the walkable surface and tries short jumps and drops outwards.
func _links() -> Array:
	var edges := {}
	for i in nav.get_polygon_count():
		var poly := nav.get_polygon(i)
		var mid := Vector3.ZERO
		for v in poly:
			mid += nav.vertices[v] / poly.size()
		for k in poly.size():
			var a := poly[k]
			var b := poly[(k + 1) % poly.size()]
			var key := Vector2i(mini(a, b), maxi(a, b))
			edges[key] = null if edges.has(key) else mid
	var out := []
	var taken: Array[Vector3] = []
	for key: Vector2i in edges:
		if edges[key] == null:
			continue
		var a := nav.vertices[key.x]
		var b := nav.vertices[key.y]
		var side := (b - a).cross(Vector3.UP)
		side.y = 0.0
		side = side.normalized()
		if side.dot((a + b) * 0.5 - edges[key]) < 0.0:
			side = -side
		var n := maxi(1, int(a.distance_to(b) / 2.0))
		for i in n:
			var from := _snap(a.lerp(b, (i + 0.5) / n) + Vector3.UP * 0.1)
			if Vector2(from.x, from.z).distance_to(Vector2(CENTER.x, CENTER.z)) > 120.0:
				continue
			if taken.any(func(t: Vector3) -> bool: return t.distance_to(from) < 3.0):
				continue
			for d: float in [1.2, 1.7, 2.3, 3.0]:
				var over := from + side * d + Vector3.UP * 1.25
				var hit := _ray(over, over + Vector3.DOWN * (MAX_DROP + 1.25))
				if hit.is_empty() or hit.normal.y < 0.72:
					continue
				var to := _snap(hit.position)
				if to.distance_to(hit.position) > 0.5:
					continue
				var dy := to.y - from.y
				if dy > 1.1 or dy < -MAX_DROP:
					continue
				var apex := Vector3.UP * (maxf(dy, 0.0) + 0.35)
				if not _clear(from + apex, Vector3(to.x, from.y, to.z) + apex):
					continue
				var direct := from.distance_to(to)
				if _path_length(from, to) < direct * 2.5 + 6.0:
					continue
				out.append([_a(from), _a(to), dy > -0.9])
				taken.append(from)
				break
	return out


## Reachable points every 1.5 m inside the play area, on every floor.
func _grid() -> Array[Vector3]:
	var out: Array[Vector3] = []
	var x := -PLAY_RADIUS
	while x <= PLAY_RADIUS:
		var z := -PLAY_RADIUS
		while z <= PLAY_RADIUS:
			if Vector2(x, z).length() <= PLAY_RADIUS:
				var y := 30.0
				for floor_ in 4: # top down through roofs and storeys
					var hit := _ray(CENTER + Vector3(x, y, z), CENTER + Vector3(x, -8, z))
					if hit.is_empty():
						break
					var p := _snap(hit.position)
					if p.distance_to(hit.position) < 0.45:
						out.append(p)
					y = hit.position.y - 2.2
			z += 1.5
		x += 1.5
	print("grid ", out.size())
	return out


func _mask(p: Vector3, h: float, reach: float) -> int:
	var m := 0
	for i in 12:
		var d := Vector3(sin(i * TAU / 12.0), 0, cos(i * TAU / 12.0))
		if not _ray(p + Vector3.UP * h, p + Vector3.UP * h + d * reach).is_empty():
			m |= 1 << i
	return m


static func _bits(m: int) -> int:
	var n := 0
	while m:
		n += m & 1
		m >>= 1
	return n


## [x, y, z, low mask, high mask]: bit i = protected towards angle i * 30 degrees.
## low protects a crouching hero, high also a standing one.
func _covers(grid: Array[Vector3]) -> Array:
	var all := []
	for p in grid:
		var low := _mask(p, 0.75, 1.7)
		if low == 0 or _bits(low) > 9:
			continue
		var high := _mask(p, 1.5, 1.7)
		all.append([_bits(low) + _bits(high), p, low, high])
	all.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var out := []
	var cells := {}
	for c: Array in all:
		var p: Vector3 = c[1]
		var key := Vector3i((p / 2.2).round())
		if cells.has(key) or not _reachable(p):
			continue
		cells[key] = true
		out.append(_a(p) + [c[2], c[3]])
	return out


## High places with a wide view over the play area: [x, y, z, share of sample points in view].
func _vantage(grid: Array[Vector3]) -> Array:
	var ground: Array[Vector3] = []
	for a: Array in AREAS:
		ground.append(Vector3(a[1], _arena.height_at(a[1], a[2]) + 1.4, a[2]))
	for i in 16:
		var q := CENTER + Vector3(sin(i * TAU / 16.0), 0, cos(i * TAU / 16.0)) * 32.0
		ground.append(Vector3(q.x, _arena.height_at(q.x, q.z) + 1.4, q.z))
	var all := []
	for p in grid:
		if p.y < 3.6:
			continue
		var seen := 0
		for g in ground:
			if _ray(p + Vector3.UP * 1.6, g).is_empty():
				seen += 1
		if seen >= 5:
			all.append([seen / float(ground.size()) + clampf(p.y * 0.01, 0, 0.15), p])
	all.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var out := []
	for v: Array in all:
		if out.size() >= 44:
			break
		if out.any(func(o: Array) -> bool: return _v(o).distance_to(v[1]) < 6.0) or not _reachable(v[1]):
			continue
		out.append(_a(v[1]) + [snappedf(v[0], 0.01)])
	return out


## Open, level, reachable ground with room for a capsule.
func _spawns(grid: Array[Vector3]) -> Array:
	var cap := CapsuleShape3D.new()
	cap.radius = 0.75
	cap.height = 2.1
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.collision_mask = Combat.WORLD
	var out := []
	for p in grid:
		if out.any(func(o: Array) -> bool: return _v(o).distance_to(p) < 5.5):
			continue
		q.transform = Transform3D(Basis(), p + Vector3.UP * 1.45)
		if not space.intersect_shape(q, 1).is_empty() or not _ray(p + Vector3.UP * 1.5, p + Vector3.UP * 30.0).is_empty():
			continue
		if p.y > 3.0 or p.y < -2.2 or Vector2(p.x, p.z).length() < 26.0:
			continue
		var flat := true
		for i in 4:
			var d := Vector3(sin(i * PI / 2.0), 0, cos(i * PI / 2.0)) * 1.2
			flat = flat and absf(_arena.height_at(p.x + d.x, p.z + d.z) - p.y) < 0.55
		if flat and _reachable(p):
			out.append(_a(p))
	return out
