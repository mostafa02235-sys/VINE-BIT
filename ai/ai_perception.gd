class_name AIPerception
extends RefCounted
## Eyes and ears. Sight needs distance, view angle and a clear ray; recognising someone takes the
## bot's reaction time. Hearing gives a rough position. Results are cached between scans.

const PERIPHERY := 34.0 ## extra degrees at the edge where only close or fast things are noticed
var bot: AIController
var _reaction := {} ## who -> seconds needed this time
var _sound_wait: Array = [] ## [due, source, position, error, kind]


func _init(owner: AIController) -> void:
	bot = owner


func scan(elapsed: float) -> void:
	var now := bot.now()
	var d := bot.difficulty
	var hero := bot.hero
	var eye := hero.head_position()
	var forward := -hero.rig.look_basis().z
	for e: Node3D in bot.director.enemies_of(hero.team):
		var t := bot.memory.track(e)
		var to: Vector3 = e.center() - eye
		var dist := to.length()
		var sees := false
		if dist < d.sight:
			var angle := rad_to_deg(forward.angle_to(to))
			var half := d.fov * 0.5
			var side := angle > half
			var fast: bool = Vector2(e.velocity.x, e.velocity.z).length() > 4.5
			if angle < half or (angle < half + PERIPHERY and (dist < 12.0 or (fast and dist < 24.0))):
				if not bot.director.take_rays(2):
					continue # no budget left this tick: keep the previous result
				var part := 0.0
				if bot.director.clear_line(eye, e.center()):
					part += 0.65
				if bot.director.clear_line(eye, e.head_position()):
					part += 0.35
				t.exposure = part
				if part > 0.0:
					sees = true
					var need := _need(e, t, now)
					# far, half hidden, crouching or sidelong enemies take longer to notice
					var ease := (1.0 if dist < 25.0 else lerpf(1.0, 0.55, (dist - 25.0) / 60.0)) * lerpf(0.6, 1.0, part)
					if side:
						ease *= 0.5
					if e.crouching:
						ease *= 0.75
					# the time since the last look only counts if the enemy was already in sight then
					t.awareness = minf(t.awareness + (elapsed if t.in_sight else 0.02) * ease / need, 1.0)
		t.in_sight = sees
		if sees and t.awareness >= 1.0:
			t.on_target = t.on_target + elapsed if t.visible else 0.0
			t.visible = true
			t.velocity = e.velocity
			t.seen_at = now
			t.health = e.health.ratio()
			t.pos = e.global_position
			t.time = now
			t.source = "sight"
			t.error = 0.0
			bot.team.sighted(bot, t)
		else:
			if t.visible:
				_reaction.erase(e) # next time needs a fresh reaction
			t.visible = false
			t.on_target = 0.0
			if not sees:
				t.awareness = maxf(t.awareness - elapsed * 1.1, 0.0)
	_hear(now)
	bot.memory.forget(now, d.memory)


func _need(e: Node3D, t: AIMemory.Track, now: float) -> float:
	if not _reaction.has(e):
		var d := bot.difficulty
		var r := bot.rng.randf_range(d.reaction_min, d.reaction_max) * bot.personality.reaction
		# an enemy the bot already expects is picked up faster, but never instantly
		if t.source != "" and now - t.time < 2.5:
			r *= 0.72
		_reaction[e] = maxf(r, 0.1)
	return _reaction[e]


## Called by the director for every sound within range.
func hear(source: Node3D, at: Vector3, kind: String, dist: float) -> void:
	if _sound_wait.size() < 8:
		var spread := clampf(dist * 0.14, 0.6, 7.0) * lerpf(1.5, 0.75, bot.difficulty.level / 4.0)
		var off := Vector3(bot.rng.randf_range(-spread, spread), 0, bot.rng.randf_range(-spread, spread))
		_sound_wait.append([bot.now() + bot.rng.randf_range(0.5, 1.0) * bot.difficulty.reaction_max, source, at + off, spread, kind])


func _hear(now: float) -> void:
	for i in range(_sound_wait.size() - 1, -1, -1):
		var s: Array = _sound_wait[i]
		if now < float(s[0]):
			continue
		_sound_wait.remove_at(i)
		if is_instance_valid(s[1]) and s[1].health.is_alive():
			bot.memory.report(s[1], s[2], Vector3.ZERO, "sound", s[3], now)
		var w: float = {"ultimate": 1.0, "shot": 0.8, "ability": 0.75, "impact": 0.35, "reload": 0.5, "step": 0.4}.get(s[4], 0.3)
		if w >= bot.memory.noise_weight or now - bot.memory.noise_time > 3.0:
			bot.memory.noise = s[2]
			bot.memory.noise_time = now
			bot.memory.noise_weight = w


## Being hit tells the direction at once and the distance roughly.
func felt(from: Vector3, amount: float) -> void:
	var now := bot.now()
	bot.memory.add_hit(from, amount, now)
	var best: Node3D = null
	for who: Variant in bot.memory.tracks:
		if is_instance_valid(who) and (bot.memory.tracks[who] as AIMemory.Track).visible:
			if (bot.memory.tracks[who] as AIMemory.Track).pos.distance_to(from) < 4.0:
				best = who
	if best == null:
		var dist := from.distance_to(bot.hero.global_position)
		var off := clampf(dist * 0.15, 0.5, 8.0)
		bot.memory.noise = from + Vector3(bot.rng.randf_range(-off, off), 0, bot.rng.randf_range(-off, off))
		bot.memory.noise_time = now
		bot.memory.noise_weight = 1.2


func reset() -> void:
	_reaction.clear()
	_sound_wait.clear()
