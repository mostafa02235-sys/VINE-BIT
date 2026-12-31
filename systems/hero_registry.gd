class_name HeroRegistry
## Catalogue of heroes and game modes. Menus read from here, so new content needs no UI changes.

const HEROES := {
	"striker": "res://characters/heroes/striker.tres",
	"hawk": "res://characters/heroes/hawk.tres",
	"nova": "res://characters/heroes/nova.tres",
	"raven": "res://characters/heroes/raven.tres",
}
const MODES := [
	{"id": "training", "name": "Training Ground", "map": "VINE ARENA", "desc": "Free practice against 15 targets.", "scene": "res://scenes/vine_arena.tscn", "available": true},
	{"id": "battle_royale", "name": "Battle Royale", "map": "Large map", "desc": "Last hero standing.", "scene": "", "available": false},
	{"id": "tdm", "name": "Team Deathmatch", "map": "VINE ARENA", "desc": "Two teams, first to the limit.", "scene": "", "available": false},
	{"id": "capture", "name": "Capture Point", "map": "New map", "desc": "Hold the zones.", "scene": "", "available": false},
]


static func hero(id: String) -> HeroData:
	return load(HEROES.get(id, HEROES.striker))


static func mode(id: String) -> Dictionary:
	for m: Dictionary in MODES:
		if m.id == id:
			return m
	return MODES[0]
