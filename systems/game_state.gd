extends Node
## Autoload "GameState". Local offline profile: identity, XP, currency, missions, selections.

signal profile_changed

const PATH := "user://profile.cfg"
const MISSIONS := [
	{"id": "elims", "stat": "eliminations", "goal": 15, "title": "Clear the range", "desc": "Eliminate 15 targets or opponents", "bits": 150, "xp": 200},
	{"id": "hits", "stat": "hits", "goal": 60, "title": "Sharp hands", "desc": "Land 60 hits", "bits": 120, "xp": 150},
	{"id": "movers", "stat": "moving_eliminations", "goal": 5, "title": "Track and burn", "desc": "Eliminate 5 moving targets", "bits": 200, "xp": 250},
	{"id": "wins", "stat": "wins", "goal": 3, "title": "Team player", "desc": "Win 3 matches against bots", "bits": 250, "xp": 300},
]

var username := "Rookie"
var level := 1
var xp := 0
var bits := 0
var hero_id := "striker"
var mode_id := "bots"
var stats := {"eliminations": 0, "moving_eliminations": 0, "hits": 0, "shots": 0, "damage": 0}
var claimed: Array = []
var match_config: MatchConfig ## set by PLAY VS BOTS, null in training
var match_setup := {} ## last used match options
var roster: Array = [] ## line-up of the next match, made by MatchRoster
var adaptive_offset := 0.0 ## learned by AdaptiveDifficulty
var form: Array = [] ## performance of the last matches, 0..1
var _dirty := false


func _ready() -> void:
	load_profile()
	var t := Timer.new()
	t.wait_time = 5.0
	t.autostart = true
	t.timeout.connect(func() -> void:
		if _dirty:
			save_profile())
	add_child(t)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_WM_GO_BACK_REQUEST:
		save_profile()


func xp_needed(for_level := -1) -> int:
	var l := level if for_level < 0 else for_level
	return 200 + 100 * (l - 1)


func add_xp(amount: int) -> void:
	xp += amount
	while xp >= xp_needed():
		xp -= xp_needed()
		level += 1
		bits += 50
	_touch()


func add_stat(stat: String, amount := 1) -> void:
	stats[stat] = int(stats.get(stat, 0)) + amount
	_touch()


func mission_ready(m: Dictionary) -> bool:
	return not claimed.has(m.id) and int(stats.get(m.stat, 0)) >= m.goal


func claim(m: Dictionary) -> bool:
	if not mission_ready(m):
		return false
	claimed.append(m.id)
	bits += m.bits
	add_xp(m.xp)
	save_profile()
	return true


func select_hero(id: String) -> void:
	hero_id = id
	_touch()
	save_profile()


func set_username(n: String) -> void:
	n = n.strip_edges().left(14)
	if n != "":
		username = n
		_touch()


func _touch() -> void:
	_dirty = true
	profile_changed.emit()


func save_profile() -> void:
	_dirty = false
	var c := ConfigFile.new()
	for k: String in ["username", "level", "xp", "bits", "hero_id", "mode_id", "stats", "claimed", "match_setup", "adaptive_offset", "form"]:
		c.set_value("profile", k, get(k))
	c.save(PATH)


func load_profile() -> void:
	var c := ConfigFile.new()
	if c.load(PATH) != OK:
		return
	for k: String in ["username", "level", "xp", "bits", "hero_id", "mode_id", "stats", "claimed", "match_setup", "adaptive_offset", "form"]:
		var v: Variant = c.get_value("profile", k, get(k))
		if typeof(v) == typeof(get(k)):
			set(k, v)
