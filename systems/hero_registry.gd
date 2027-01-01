class_name HeroRegistry
## Catalogue of heroes and game modes. Menus read from here, so new content needs no UI changes.

const HEROES := {
	"striker": "res://characters/heroes/striker.tres",
	"hawk": "res://characters/heroes/hawk.tres",
	"nova": "res://characters/heroes/nova.tres",
	"raven": "res://characters/heroes/raven.tres",
}
const MODES := [
	{"id": "bots", "name": "Play VS Bots", "map": "VINE ARENA", "desc": "Offline matches from 1v1 to 5v5 and Free For All.", "scene": "", "available": true},
	{"id": "training", "name": "Training Ground", "map": "VINE ARENA", "desc": "Free practice against 15 targets.", "scene": "res://scenes/vine_arena.tscn", "available": true},
	{"id": "battle_royale", "name": "Battle Royale", "map": "Large map", "desc": "Last hero standing.", "scene": "", "available": false},
	{"id": "capture", "name": "Control Point", "map": "New map", "desc": "5v5, hold the zone.", "scene": "", "available": false},
]


static func hero(id: String) -> HeroData:
	return load(HEROES.get(id, HEROES.striker))


static func mode(id: String) -> Dictionary:
	for m: Dictionary in MODES:
		if m.id == id:
			return m
	return MODES[0]
