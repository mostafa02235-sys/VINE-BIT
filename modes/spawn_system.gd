class_name SpawnSystem
extends RefCounted
## Picks safe places to appear. Candidates come from the bake (open, level, reachable ground with room
## for a capsule); this class judges them against who is where right now.

const SAFE := 30.0 ## metres to the nearest enemy, relaxed step by step if the map is full
const HOMES := [Vector3(-14, 0, 68), Vector3(8, 0, -80)]

var points: Array[Vector3] = []
var director: AIDirector
var swapped := false
var _rng := RandomNumberGenerator.new()
var _used := {} ## index -> time, so that nobody appears inside somebody else
var _last := {}


func setup(d: AIDirector, rng_seed: int) -> void:
	director = d
	points = d.spawns
	_rng.seed = rng_seed
	swapped = _rng.randf() < 0.5


func home(team: int) -> Vector3:
	# duels start and restart nearer to the middle than big teams
	return HOMES[(team + (1 if swapped else 0)) % 2] * lerpf(0.62, 1.0, clampf((director.bots.size() - 1) / 7.0, 0.0, 1.0))


## Line-up at the start of a match.
func initial(team: int, slot: int, ffa: bool, count: int) -> Transform3D:
	var best := -1
	var best_s := INF
	if ffa:
		# spread round the map
		var a := TAU * slot / count + 0.3
		var want := Vector3(sin(a), 0, cos(a)) * 62.0
		for i in points.size():
			var d := AINavigation.flat(points[i] - want)
			if d < best_s and not _used.has(i):
				best = i
				best_s = d
	else:
		for i in points.size():
			var d := AINavigation.flat(points[i] - home(team))
			if d < best_s and not _used.has(i):
				best = i
				best_s = d
	_used[best] = 0.0
	return _facing_middle(points[best])


static func _facing_middle(p: Vector3) -> Transform3D:
	var d := Vector3(-p.x, 0, -p.z)
	return Transform3D(Basis(Vector3.UP, atan2(-d.x, -d.z)), p + Vector3.UP * 0.05)


## Respawn: away from enemies and out of their sight, near the own team but not on top of anyone.
func respawn(hero: Player, ffa: bool) -> Transform3D:
	var enemies := director.enemies_of(hero.team)
	var allies := director.allies_of(hero)
	var best := -1
	var best_s := -INF
	for relax in 3:
		var need := SAFE - relax * 9.0
		for n in 46:
			var i := _rng.randi() % points.size()
			var p := points[i]
			if director.clock - float(_last.get(i, -100.0)) < 4.0:
				continue
			var gap := INF
			for e in enemies:
				gap = minf(gap, e.global_position.distance_to(p))
			if gap < need:
				continue
			var crowd := false
			var friend := INF
			for a in allies:
				var d := a.global_position.distance_to(p)
				friend = minf(friend, d)
				crowd = crowd or d < 2.5
			if crowd:
				continue
			var s := _rng.randf() * 0.25
			s -= absf(minf(gap, 90.0) - 48.0) / 60.0 # not so far that the walk back takes ages
			if not ffa:
				s -= AINavigation.flat(p - home(hero.team)) / 130.0
				if friend < INF:
					s -= absf(friend - 16.0) / 90.0
			if best == -1 or s > best_s:
				if _seen(p, enemies):
					s -= 0.9
				if s > best_s:
					best = i
					best_s = s
		if best >= 0:
			break
	if best < 0:
		best = _rng.randi() % points.size()
	_last[best] = director.clock
	return _facing_middle(points[best])


func _seen(p: Vector3, enemies: Array[Node3D]) -> bool:
	for e in enemies:
		if e.global_position.distance_to(p) < 85.0 and director.clear_line(e.head_position(), p + Vector3.UP * 1.4):
			return true
	return false
