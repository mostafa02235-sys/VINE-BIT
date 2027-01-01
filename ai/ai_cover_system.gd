class_name AICoverSystem
extends RefCounted
## Cover points baked from the map (tools/bake_navigation.gd) plus NOVA's deployed shields.
## A point is judged against the enemies a bot knows about, never against hidden ones.

const CELL := 8.0

class Spot:
	var pos := Vector3.ZERO
	var low := 0 ## bit i: a crouching hero is protected towards i * 30 degrees
	var high := 0 ## the same for a standing hero
	var user: AIController ## bot that reserved it

	func protects(from: Vector3, standing: bool) -> bool:
		var d := from - pos
		var i := posmod(roundi(atan2(d.x, d.z) / (TAU / 12.0)), 12)
		var m := high if standing else (low | high)
		return m & (1 << i) != 0


var spots: Array[Spot] = []
var _cells := {}


func setup(data: Array) -> void:
	for c: Array in data:
		var s := Spot.new()
		s.pos = Vector3(c[0], c[1], c[2])
		s.low = int(c[3])
		s.high = int(c[4])
		spots.append(s)
		var key := Vector2i(floori(s.pos.x / CELL), floori(s.pos.z / CELL))
		if not _cells.has(key):
			_cells[key] = []
		_cells[key].append(s)


func around(at: Vector3, radius: float) -> Array[Spot]:
	var out: Array[Spot] = []
	var r := ceili(radius / CELL)
	var k := Vector2i(floori(at.x / CELL), floori(at.z / CELL))
	for i in range(-r, r + 1):
		for j in range(-r, r + 1):
			for s: Spot in _cells.get(k + Vector2i(i, j), []):
				if s.pos.distance_to(at) < radius:
					out.append(s)
	return out


func release(bot: AIController) -> void:
	for s in spots:
		if s.user == bot:
			s.user = null


## Best cover for a bot. `hide` prefers full protection, otherwise places one can shoot from.
func find(bot: AIController, radius: float, hide: bool) -> Spot:
	var now := bot.now()
	var threats := bot.memory.known(now, 5.0)
	if threats.is_empty():
		return null
	var me := bot.hero.global_position
	var ranges := bot.strategy.ranges()
	var target := bot.targets.current
	var scored := []
	for s in around(me, radius):
		if s.user != null and s.user != bot:
			continue
		var guard := 0.0
		var nearest := INF
		for t in threats:
			var d := t.pos.distance_to(s.pos)
			nearest = minf(nearest, d)
			if s.protects(t.pos, true):
				guard += 1.0
			elif s.protects(t.pos, false):
				guard += 0.7
		guard /= threats.size()
		if guard < 0.45 or nearest < (7.0 if bot.hero.hero.weapon != "blades" else 3.0):
			continue
		var score := guard * 1.5
		score -= s.pos.distance_to(me) / radius * 0.9
		if hide:
			score += clampf(nearest / 30.0, 0.0, 1.0) * 0.7
		elif target:
			score -= absf(target.pos.distance_to(s.pos) - ranges.y) / 30.0
		# running towards the enemy to reach cover is a bad idea
		for t in threats:
			if t.pos.distance_to(me) < 30.0 and (s.pos - me).normalized().dot((t.pos - me).normalized()) > 0.75:
				score -= 0.6
				break
		for a: Node3D in bot.director.allies_of(bot.hero):
			if a.global_position.distance_to(s.pos) < 3.0:
				score -= 0.5 # no crowding
		# escape: cover closed on most sides is a trap
		if _count(s.high) > 7:
			score -= 0.35
		score += s.pos.y * 0.03
		scored.append([score, s])
	if scored.is_empty():
		return null
	scored.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for i in mini(3, scored.size()):
		var s: Spot = scored[i][1]
		if not bot.director.take_rays(1):
			return s
		# the baked mask is coarse: confirm against the most dangerous enemy
		if not bot.director.clear_line(s.pos + Vector3.UP * 0.8, threats[0].pos + Vector3.UP * 1.5):
			return s
	return null


func compromised(s: Spot, bot: AIController) -> bool:
	for t in bot.memory.visible_tracks():
		if not s.protects(t.pos, false) or t.pos.distance_to(s.pos) < 5.0:
			return true
	return false


static func _count(m: int) -> int:
	var n := 0
	while m:
		n += m & 1
		m >>= 1
	return n
