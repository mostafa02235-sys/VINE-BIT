class_name AIMemory
extends RefCounted
## What one bot believes about its enemies. A track only ever holds what was seen, heard, felt or
## reported; while an enemy is hidden its real position is never read.

class Track:
	var who: Node3D
	var pos := Vector3.ZERO
	var velocity := Vector3.ZERO
	var time := -100.0 ## when the position was last confirmed
	var seen_at := -100.0 ## last time with own eyes
	var source := "" ## sight, sound, team, damage, scan
	var error := 0.0 ## metres of uncertainty at that time
	var visible := false
	var awareness := 0.0 ## 0..1, at 1 the enemy is recognised
	var in_sight := false ## a ray reached the enemy at the last look, recognised or not
	var exposure := 0.0 ## 0..1 share of the body in view
	var health := 1.0 ## health share at last sight
	var on_target := 0.0 ## seconds of uninterrupted sight

	## Best guess of where the enemy is now: last position plus a short run in the last direction.
	func guess(now: float) -> Vector3:
		return pos + velocity * clampf(now - time, 0.0, 1.2) * 0.8

	func age(now: float) -> float:
		return now - time


class Hit:
	var from := Vector3.ZERO
	var time := 0.0
	var amount := 0.0


var tracks := {} ## Node3D -> Track
var hits: Array[Hit] = []
var checked: Array = [] ## [position, time] of places already searched
var noise := Vector3.INF ## most interesting unexplained sound
var noise_time := -100.0
var noise_weight := 0.0


func track(who: Node3D) -> Track:
	if not tracks.has(who):
		var t := Track.new()
		t.who = who
		tracks[who] = t
	return tracks[who]


func report(who: Node3D, pos: Vector3, velocity: Vector3, source: String, error: float, now: float) -> void:
	var t := track(who)
	if t.visible and source != "sight":
		return # own eyes beat every other source
	if source != "sight" and now - t.time < 0.8 and t.error < error:
		return
	t.pos = pos
	t.velocity = velocity
	t.time = now
	t.source = source
	t.error = error


func add_hit(from: Vector3, amount: float, now: float) -> void:
	var h := Hit.new()
	h.from = from
	h.time = now
	h.amount = amount
	hits.append(h)
	if hits.size() > 12:
		hits.pop_front()


## Damage taken during the last `seconds`.
func recent_damage(now: float, seconds: float) -> float:
	var sum := 0.0
	for h in hits:
		if now - h.time < seconds:
			sum += h.amount
	return sum


func forget(now: float, keep: float) -> void:
	for who: Variant in tracks.keys():
		if not is_instance_valid(who):
			tracks.erase(who)
			continue
		var t: Track = tracks[who]
		if not who.health.is_alive() or (not t.visible and t.awareness <= 0.0 and now - t.time > keep):
			tracks.erase(who)
	while not hits.is_empty() and now - hits[0].time > 8.0:
		hits.pop_front()
	while not checked.is_empty() and now - float(checked[0][1]) > 14.0:
		checked.pop_front()
	if now - noise_time > 7.0:
		noise = Vector3.INF
		noise_weight = 0.0


func visible_tracks() -> Array[Track]:
	var out: Array[Track] = []
	for t: Track in tracks.values():
		if t.visible and t.awareness >= 1.0:
			out.append(t)
	return out


## Enemies whose whereabouts are roughly known.
func known(now: float, max_age := 5.0) -> Array[Track]:
	var out: Array[Track] = []
	for t: Track in tracks.values():
		if (t.visible and t.awareness >= 1.0) or (t.source != "" and not t.visible and now - t.time < max_age):
			out.append(t)
	return out


func mark_checked(at: Vector3, now: float) -> void:
	checked.append([at, now])


func was_checked(at: Vector3) -> bool:
	for c: Array in checked:
		if (c[0] as Vector3).distance_to(at) < 5.0:
			return true
	return false


func clear() -> void:
	tracks.clear()
	hits.clear()
	checked.clear()
	noise = Vector3.INF
	noise_weight = 0.0
