class_name MatchGame
extends Node3D
## One offline match on VINE ARENA: spawns the line-up, runs countdown, score, respawns and the end.
## Rules only – the screen listens to the signals (ui/match_hud.gd), bots live in ai/.

signal countdown(seconds: int)
signal started
signal eliminated(killer: MatchStats.Entry, victim: MatchStats.Entry, assists: Array)
signal score_changed
signal ended(result: Dictionary)
signal replied(hero: Player, text: String)

const PROTECTION := 3.0
const COUNTDOWN := 5

enum Phase { PREPARE, COUNTDOWN, ACTIVE, OVER }

var config: MatchConfig
var arena: Node3D
var player: Player ## the human, null while simulating
var phase := Phase.PREPARE
var time_left := 0.0
var played := 0.0
var scores := {} ## team -> eliminations
var stats := MatchStats.new()
var director := AIDirector.new()
var spawner := SpawnSystem.new()
var heroes: Array[Player] = []
var result := {}
var _protected := {} ## hero -> seconds left
var _count := 0.0
var _shown := -1
var _closing := false ## the winning elimination has happened
var _lod := 0.0
var _slots := {}


func setup(c: MatchConfig, owner_arena: Node3D) -> void:
	config = c
	arena = owner_arena


func is_ffa() -> bool:
	return config.mode == "ffa"


func _ready() -> void:
	name = "Match"
	Combat.friendly_fire = config.friendly_fire
	Combat.mixed = is_ffa() or config.friendly_fire
	Combat.recorder = stats
	time_left = config.minutes * 60.0
	add_child(director)
	spawner.setup(director, config.rng_seed if config.rng_seed else randi())
	stats.eliminated.connect(_on_eliminated)
	if GameState.roster.is_empty():
		GameState.roster = MatchRoster.build(config)
	var total := GameState.roster.size()
	for i in total:
		_spawn(GameState.roster[i], i, total)
	GameState.roster = []
	for t: int in director.teams:
		director.teams[t].replied.connect(func(h: Player, text: String) -> void: replied.emit(h, text))
	director.viewer = player
	_count = COUNTDOWN + 0.99
	_freeze(true)


func _spawn(info: Dictionary, index: int, total: int) -> void:
	var team: int = info.team
	var h := Player.new()
	h.team = team
	h.display_name = info.name
	h.name = "Hero%d" % index
	if info.bot:
		h.local = false
		h.rig = BotRig.new()
	else:
		player = h
	_slots[team] = int(_slots.get(team, -1)) + 1
	add_child(h)
	h.setup(HeroRegistry.hero(info.hero), spawner.initial(team, index if is_ffa() else _slots[team], is_ffa(), total))
	if config.unlimited_ultimate:
		h.cheats.instant_ultimate = true
	heroes.append(h)
	scores[team] = 0
	stats.add(h, info)
	h.health.died.connect(_on_died.bind(h))
	h.ability_used.connect(func(_a: Ability) -> void: _end_protection(h))
	if info.bot:
		var rng := RandomNumberGenerator.new()
		rng.seed = int(info.seed) + index
		director.add_bot(h, info.level, AIPersonality.make(info.personality, rng), rng.seed)
		if not config.spectate:
			var tag := HeroTag.new()
			h.add_child(tag)
			tag.setup(h, self)
	else:
		director.team(team).human = h


func color_of(team: int) -> Color:
	return MatchRoster.color(team, is_ffa())


func _freeze(on: bool) -> void:
	director.active = not on
	for h in heroes:
		h.controls_enabled = not on
		h.health.invulnerable = on


func _physics_process(delta: float) -> void:
	match phase:
		Phase.PREPARE:
			if director.ready_to_navigate() and (config.spectate or not Router.busy):
				phase = Phase.COUNTDOWN
		Phase.COUNTDOWN:
			_count -= delta * (10.0 if config.spectate else 1.0)
			if int(_count) != _shown:
				_shown = int(_count)
				countdown.emit(_shown)
			if _count < 1.0:
				phase = Phase.ACTIVE
				_freeze(false)
				started.emit()
		Phase.ACTIVE:
			played += delta
			time_left = maxf(time_left - delta, 0.0)
			stats.tick(delta)
			for h: Player in _protected.keys():
				_protected[h] -= delta
				if _protected[h] <= 0.0 or h.input.fire:
					_end_protection(h)
			if time_left <= 0.0:
				_finish()
	_lod -= delta
	if _lod <= 0.0:
		_lod = 0.25
		_update_detail()


# ------------------------------------------------------------------ eliminations and respawn
func _on_died(h: Player) -> void:
	_protected.erase(h)
	h.health.invulnerable = false
	if phase != Phase.ACTIVE:
		return
	# game time, so pausing stops the wait
	get_tree().create_timer(maxf(config.respawn_time, 0.5), false, true).timeout.connect(_respawn.bind(h))


func _respawn(h: Player) -> void:
	if phase != Phase.ACTIVE or not is_instance_valid(h) or h.health.is_alive():
		return
	h.respawn_point = spawner.respawn(h, is_ffa())
	h.respawn()
	h.ultimate.frozen = false
	h.health.invulnerable = true
	_protected[h] = PROTECTION


## Shooting, abilities or time end the protection.
func _end_protection(h: Player) -> void:
	if _protected.erase(h):
		h.health.invulnerable = phase != Phase.ACTIVE


func is_protected(h: Player) -> bool:
	return _protected.has(h)


func _on_eliminated(k: MatchStats.Entry, v: MatchStats.Entry, helpers: Array) -> void:
	if phase != Phase.ACTIVE or _closing:
		return
	if k and k.team != v.team:
		scores[k.team] += 1
	eliminated.emit(k, v, helpers)
	score_changed.emit()
	if k and k.team != v.team and scores[k.team] >= config.limit:
		# after the running hit: ending the match cancels abilities, and one of them is striking right now
		_closing = true
		_finish.call_deferred()


func leader() -> int:
	var best := -1
	var tie := false
	for t: int in scores:
		if best == -1 or scores[t] > scores[best]:
			best = t
			tie = false
		elif scores[t] == scores[best]:
			tie = true
	return -1 if tie else best


## Best score of anyone who is not on the given team.
func rival_score(team: int) -> int:
	var s := 0
	for t: int in scores:
		if t != team:
			s = maxi(s, scores[t])
	return s


func _finish() -> void:
	if phase == Phase.OVER:
		return
	phase = Phase.OVER
	_freeze(true)
	for h in heroes:
		h.abilities.cancel_all()
	var w := leader()
	result = {"winner": w, "minutes": played / 60.0, "scores": scores.duplicate()}
	if player:
		var e := stats.of(player)
		result.outcome = "draw" if w == -1 else ("victory" if w == 0 else "defeat")
		result.xp = {"victory": 120, "draw": 80, "defeat": 60}[result.outcome] + e.eliminations * 12 + e.assists * 5
		result.bits = {"victory": 40, "draw": 20, "defeat": 15}[result.outcome]
		result.performance = AdaptiveDifficulty.learn(e, played / 60.0)
		GameState.add_stat("eliminations", e.eliminations)
		GameState.add_stat("matches")
		if w == 0:
			GameState.add_stat("wins")
		GameState.bits += result.bits
		GameState.add_xp(result.xp)
		GameState.save_profile()
		MatchHistory.add({"date": Time.get_datetime_string_from_system(false, true).left(16), "mode": config.mode, "players": heroes.size(), "difficulty": config.difficulty, "outcome": result.outcome, "score": [scores[0], rival_score(0)], "hero": e.hero_id, "eliminations": e.eliminations, "deaths": e.deaths, "assists": e.assists, "damage": int(e.dealt), "accuracy": snappedf(e.accuracy(), 0.01), "minutes": snappedf(played / 60.0, 0.1)})
	ended.emit(result)


# ------------------------------------------------------------------ drawing cost of many heroes
## Near heroes get everything, far ones simpler animation, heroes behind the camera none of the extras.
func _update_detail() -> void:
	var cam := get_viewport().get_camera_3d()
	var simple := int(Settings.get_value("characters")) < 2
	for h in heroes:
		if h == player:
			continue
		if config.spectate or cam == null:
			h.visual.set_detail(3)
			continue
		var d := cam.global_position.distance_to(h.global_position)
		var level := 0 if d < (9.0 if simple else 16.0) else (1 if d < (26.0 if simple else 46.0) else 2)
		if d > 5.0 and cam.is_position_behind(h.global_position + Vector3.UP):
			level = 2
		h.visual.set_detail(level)


func _exit_tree() -> void:
	Combat.reset_rules()
