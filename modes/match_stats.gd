class_name MatchStats
extends RefCounted
## Every number on the scoreboard. Filled by the combat code through Combat.recorder, so only real hits,
## blocks and heals count.

signal eliminated(killer: Entry, victim: Entry, assists: Array)

const ASSIST_TIME := 8.0

class Entry:
	var hero: Player
	var name := ""
	var hero_id := ""
	var team := 0
	var bot := true
	var icon := 0
	var eliminations := 0
	var deaths := 0
	var assists := 0
	var dealt := 0.0
	var taken := 0.0
	var blocked := 0.0
	var healing := 0.0
	var ultimates := 0
	var abilities := 0
	var shots := 0
	var hits := 0
	var moved := 0.0
	var alive_time := 0.0
	var life := 0.0 ## seconds in the current life
	var lives: Array = [] ## finished lives, seconds

	func accuracy() -> float:
		return minf(hits / float(shots), 1.0) if shots > 0 else 0.0

	func average_life() -> float:
		var sum := life
		for l: float in lives:
			sum += l
		return sum / (lives.size() + 1)

	## One number for MVP: eliminations first, then damage, team play and protection.
	func rating() -> float:
		return eliminations * 100.0 + assists * 40.0 + dealt * 0.12 + blocked * 0.10 + healing * 0.10 - deaths * 35.0


var entries: Array[Entry] = []
var clock := 0.0
var _by_hero := {}
var _log := {} ## victim -> {attacker: last time}
var _settled := {}


func add(hero: Player, info: Dictionary) -> Entry:
	var e := Entry.new()
	e.hero = hero
	e.name = info.name
	e.hero_id = info.hero
	e.team = info.team
	e.bot = info.bot
	e.icon = info.seed
	entries.append(e)
	_by_hero[hero] = e
	hero.health.died.connect(func() -> void: _settle.call_deferred(hero))
	hero.ability_used.connect(func(a: Ability) -> void:
		if a.data.is_ultimate:
			e.ultimates += 1
		elif a != hero.abilities.primary:
			e.abilities += 1)
	return e


func of(hero: Node3D) -> Entry:
	return _by_hero.get(hero)


func tick(delta: float) -> void:
	clock += delta
	for e in entries:
		if is_instance_valid(e.hero) and e.hero.health.is_alive():
			e.alive_time += delta
			e.life += delta
			e.moved += e.hero.last_step


# ------------------------------------------------------------------ Combat.recorder
func on_hit(target: Node3D, source: Node3D, amount: float, dead: bool, _crit: bool, primary: bool) -> void:
	var v := of(target)
	var k := of(source) if source else null
	if v:
		v.taken += amount
	if k == null or v == null:
		return
	if k.team != v.team:
		k.dealt += amount
		if primary:
			k.hits += 1
	if k != v:
		if not _log.has(target):
			_log[target] = {}
		_log[target][source] = clock
	if dead:
		_credit(k, v)


func on_blocked(hero: Node3D, amount: float) -> void:
	if of(hero):
		of(hero).blocked += amount


func on_heal(hero: Node3D, amount: float) -> void:
	if of(hero):
		of(hero).healing += amount


func on_shot(hero: Node3D) -> void:
	if of(hero):
		of(hero).shots += 1


func _credit(k: Entry, v: Entry) -> void:
	_settled[v.hero] = true
	v.deaths += 1
	v.lives.append(v.life)
	v.life = 0.0
	var helpers := []
	for a: Variant in _log.get(v.hero, {}):
		if is_instance_valid(a) and (k == null or a != k.hero) and clock - float(_log[v.hero][a]) < ASSIST_TIME:
			var h := of(a)
			if h and h.team != v.team and (k == null or h.team == k.team):
				h.assists += 1
				helpers.append(h)
	_log.erase(v.hero)
	if k and k.team != v.team:
		k.eliminations += 1
	eliminated.emit(k, v, helpers)


## Deaths without a final hit (fence, falls): the last attacker gets the credit, if there was one.
func _settle(hero: Player) -> void:
	if _settled.erase(hero):
		return
	var last: Entry = null
	var when := -INF
	for a: Variant in _log.get(hero, {}):
		if is_instance_valid(a) and float(_log[hero][a]) > when and clock - float(_log[hero][a]) < ASSIST_TIME:
			when = _log[hero][a]
			last = of(a)
	_credit(last, of(hero))
	_settled.erase(hero)


func team_total(team: int, key: String) -> float:
	var sum := 0.0
	for e in entries:
		if e.team == team:
			sum += float(e.get(key))
	return sum


func best(key: String) -> Entry:
	var b: Entry = null
	for e in entries:
		var v: float = e.rating() if key == "rating" else float(e.get(key))
		if b == null or v > (b.rating() if key == "rating" else float(b.get(key))):
			b = e
	return b


func ranking() -> Array[Entry]:
	var out := entries.duplicate()
	out.sort_custom(func(a: Entry, b: Entry) -> bool: return a.rating() > b.rating())
	return out
