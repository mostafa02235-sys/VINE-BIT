class_name AITeamCoordinator
extends RefCounted
## Shared picture and plan of one team: reported sightings, focus target, roles, where to go next,
## who may use an ultimate, and the orders of the human player. In free for all every bot has its own.

signal replied(hero: Player, text: String) ## a bot answers an order

const COMMANDS := ["attack", "defend", "follow", "group", "help", "enemy", "retreat", "ultimate", "thanks", "ping"]
const ORDER_TIME := {"attack": 12.0, "defend": 16.0, "follow": 20.0, "group": 10.0, "help": 12.0, "enemy": 12.0, "retreat": 7.0}

var director: AIDirector
var number := 0
var members: Array[AIController] = []
var human: Player ## the local player, if on this team
var focus: Node3D
var center := Vector3.ZERO
var spread := 0.0
var area := Vector3.ZERO ## where the team is heading when nobody is in sight
var area_b := Vector3.ZERO ## second group
var regroup := false
var push_until := -10.0 ## an ultimate just started: everybody goes forward
var order := "" ## current order of the human player
var order_point := Vector3.ZERO
var order_until := -10.0
var _wait := 0.0
var _reports: Array = [] ## [due, from, who, pos, velocity]
var _reported := {}
var _visited := {}
var _ult_time := -10.0
var _area_until := 0.0
var _last_fight := Vector3.INF
var _last_fight_time := -100.0


func _init(d: AIDirector, team_number: int) -> void:
	director = d
	number = team_number


## A member sees an enemy: the others learn about it after a short call-out delay.
func sighted(from: AIController, t: AIMemory.Track) -> void:
	_last_fight = t.pos
	_last_fight_time = director.clock
	if director.clock - float(_reported.get(t.who, -10.0)) < 0.7 or members.size() < 2:
		return
	_reported[t.who] = director.clock
	_reports.append([director.clock + from.rng.randf_range(0.35, 0.8), from, t.who, t.pos, t.velocity])


func update(delta: float) -> void:
	_deliver()
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 0.5
	members = members.filter(func(b: AIController) -> bool: return is_instance_valid(b.hero))
	_measure()
	_choose_focus()
	_assign_roles()
	_choose_area()
	_share_scans()
	if order != "" and director.clock > order_until:
		order = ""


func _deliver() -> void:
	while not _reports.is_empty() and float(_reports[0][0]) <= director.clock:
		var r: Array = _reports.pop_front()
		if not is_instance_valid(r[2]):
			continue
		for b in members:
			if b != r[1] and b.hero.health.is_alive() and b.rng.randf() < 0.25 + b.difficulty.teamwork * 0.75:
				b.memory.report(r[2], r[3], r[4], "team", 1.5, director.clock - 0.3)


## HAWK's scanner marks enemies for the whole team, as it does for a human player.
func _share_scans() -> void:
	for a: Node3D in living():
		for s in (a as Player).abilities.slots:
			if s is ScannerArrow and s.active:
				for e in (s as ScannerArrow).revealed():
					for b in members:
						b.memory.report(e, e.global_position, e.velocity, "scan", 0.0, director.clock)


func living() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for b in members:
		if b.hero.health.is_alive():
			out.append(b.hero)
	if is_instance_valid(human) and human.health.is_alive():
		out.append(human)
	return out


func _measure() -> void:
	var l := living()
	if l.is_empty():
		return
	center = Vector3.ZERO
	for h in l:
		center += h.global_position / l.size()
	spread = 0.0
	for h in l:
		spread = maxf(spread, h.global_position.distance_to(center))
	# after losses the rest waits for the others instead of trickling in one by one
	var total := members.size() + (1 if human else 0)
	regroup = total >= 3 and l.size() <= total / 2


func _choose_focus() -> void:
	var votes := {}
	for b in members:
		for t in b.memory.visible_tracks():
			votes[t.who] = float(votes.get(t.who, 0.0)) + 1.0 + (1.0 - t.health) * 1.6
	focus = null
	var best := 1.3
	for who: Node3D in votes:
		if votes[who] > best:
			best = votes[who]
			focus = who


func focus_bonus(who: Node3D) -> float:
	return 0.55 if who == focus else 0.0


## Roles follow hero, health and temperament, and change as the fight changes.
func _assign_roles() -> void:
	var leader: AIController = null
	var flankers := 0
	for b in members:
		if not b.hero.health.is_alive():
			continue
		var weak := b.hero.health.ratio() < 0.35
		match b.hero.hero.id:
			"hawk": b.role = "Marksman"
			"nova": b.role = "Support" if weak else "Defender"
			"raven": b.role = "Support" if weak else "Frontline"
			_:
				if weak:
					b.role = "Support"
				elif flankers < maxi(1, members.size() / 3) and b.personality.flanking * b.difficulty.flank > 0.16:
					b.role = "Flanker"
					flankers += 1
				else:
					b.role = "Frontline"
		b.leading = false
		if leader == null or b.personality.confidence + b.hero.health.ratio() > leader.personality.confidence + leader.hero.health.ratio() + 0.2:
			leader = b
	if leader:
		leader.leading = true


## Next place to control: the last fight if it is fresh, otherwise the area nobody has visited for longest.
func _choose_area() -> void:
	# few players meet in the middle, big teams use the whole map
	var reach := 30.0 + director.bots.size() * 7.0
	for a: Array in director.areas:
		for h in living():
			if h.global_position.distance_to(a[1]) < 13.0:
				_visited[a[0]] = director.clock
	if director.clock - _last_fight_time < 9.0:
		area = director.snap(_last_fight)
		area_b = area
		_area_until = director.clock + 2.0
		return
	if director.clock < _area_until and center.distance_to(area) > 11.0:
		return
	var best := []
	for a: Array in director.areas:
		var p: Vector3 = a[1]
		if AINavigation.flat(p) > reach:
			continue
		var wait := clampf((director.clock - float(_visited.get(a[0], -60.0))) / 60.0, 0.0, 1.0)
		# the middle of the map is where teams meet
		var s := wait * 1.2 - p.distance_to(center) / 110.0 - Vector2(p.x, p.z).length() / 130.0 + randf() * 0.25
		best.append([s, p])
	best.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	area = best[0][1]
	area_b = area
	for i in range(1, mini(5, best.size())):
		if (best[i][1] as Vector3).distance_to(area) < 60.0:
			area_b = best[i][1]
			break
	_area_until = director.clock + 30.0


## Big teams split: marksmen and flankers take the second area.
func destination(b: AIController) -> Vector3:
	if members.size() >= 4 and b.role in ["Flanker", "Marksman"]:
		return area_b
	return area


## Team-mate who needs help most: hurt and with enemies close by.
func in_trouble(b: AIController) -> Node3D:
	var best: Node3D = null
	var worst := 0.55
	for h in living():
		if h == b.hero or h.global_position.distance_to(b.hero.global_position) > 45.0:
			continue
		var near_enemy := false
		for t in b.memory.known(director.clock, 3.0):
			if t.pos.distance_to(h.global_position) < 18.0:
				near_enemy = true
		if near_enemy and h.health.ratio() < worst:
			worst = h.health.ratio()
			best = h
	return best


# ------------------------------------------------------------------ coordination of strong abilities
func may_ultimate(b: AIController) -> bool:
	if b.difficulty.teamwork < 0.3:
		return true
	# one at a time, unless the fight is big enough for two
	return director.clock - _ult_time > 5.0 or b.threat.close_enemies >= 3


func ultimate_started(b: AIController) -> void:
	_ult_time = director.clock
	push_until = director.clock + 7.0
	if b.hero.hero.id != "nova":
		_last_fight_time = director.clock


func shield_near(at: Vector3) -> bool:
	for g: String in ["domes", "barriers"]:
		for s: Node3D in director.get_tree().get_nodes_in_group(g):
			if s.team == number and s.global_position.distance_to(at) < 8.0:
				return true
	return false


# ------------------------------------------------------------------ orders of the human player
func command(kind: String, point: Vector3) -> int:
	if kind == "ultimate" or kind == "thanks":
		for b in members:
			if b.hero.health.is_alive():
				if kind == "ultimate":
					push_until = director.clock + 8.0
				else:
					replied.emit(b.hero, "Any time!")
				return 1
		return 0
	order = kind
	order_point = point
	order_until = director.clock + float(ORDER_TIME.get(kind, 10.0))
	if kind == "enemy":
		_last_fight = point
		_last_fight_time = director.clock
	var n := 0
	for b in members:
		b.obeys = false
		if not b.hero.health.is_alive():
			continue
		var near := b.hero.global_position.distance_to(point) < 75.0
		var busy := b.targets.visible() and b.threat.pressure > 0.55 and kind != "retreat"
		if near and not busy and b.rng.randf() < 0.45 + b.personality.teamwork * 0.6:
			b.obeys = true
			b.reconsider()
			n += 1
			if n <= 2:
				replied.emit(b.hero, {"attack": "Attacking!", "defend": "Holding here.", "follow": "Right behind you.", "group": "Coming together.", "help": "On my way!", "enemy": "Checking it out.", "retreat": "Falling back!", "ping": "On it."}.get(kind, "OK"))
		elif busy and n < 2 and b.rng.randf() < 0.4:
			replied.emit(b.hero, "I'm in a fight!")
	return n
