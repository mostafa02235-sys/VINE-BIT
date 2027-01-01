class_name MatchConfig
extends RefCounted
## Everything that defines one offline match. Built by the setup screen, by tests, and later by a server.

const FORMATS := [["1v1", 0, 1], ["2v2", 1, 2], ["3v3", 2, 3], ["4v4", 3, 4], ["5v5", 4, 5]]
const MAX_BOTS := 15

var mode := "tdm" ## tdm or ffa
var friends := 4
var enemies := 5
var difficulty := 1 ## 0 Easy .. 4 Nightmare
var adaptive := false
var personality := "" ## "" = mixed
var heroes: Array = [] ## hero ids bots may pick; empty = all
var random_hero := false ## the player gets a random hero
var minutes := 5.0
var limit := 30
var respawn_time := 5.0
var time_of_day := 1
var friendly_fire := false
var unlimited_ultimate := false
var rng_seed := 0
var spectate := false ## no local player: used by the simulation tests


func bot_count() -> int:
	return enemies if mode == "ffa" else friends + enemies


func to_dict() -> Dictionary:
	return {"mode": mode, "friends": friends, "enemies": enemies, "difficulty": difficulty, "adaptive": adaptive, "personality": personality, "heroes": heroes, "random_hero": random_hero, "minutes": minutes, "limit": limit, "respawn_time": respawn_time, "time_of_day": time_of_day, "friendly_fire": friendly_fire, "unlimited_ultimate": unlimited_ultimate}


static func from_dict(d: Dictionary) -> MatchConfig:
	var c := MatchConfig.new()
	var base := c.to_dict()
	for k: String in base:
		if d.has(k) and typeof(d[k]) == typeof(base[k]):
			c.set(k, d[k])
	c.friends = clampi(c.friends, 0, 7)
	c.enemies = clampi(c.enemies, 1, MAX_BOTS - (0 if c.mode == "ffa" else c.friends))
	return c
