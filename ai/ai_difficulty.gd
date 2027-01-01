class_name AIDifficulty
extends RefCounted
## How well a bot plays. Only senses, aim and decisions change; health, damage and abilities never do.
## Levels can be fractional, which is how adaptive difficulty moves in small steps.

const NAMES := ["Easy", "Normal", "Hard", "Expert", "Nightmare"]
const LEVELS := {
	"reaction_min": [0.70, 0.45, 0.28, 0.18, 0.14], ## seconds from seeing an enemy to acting on it
	"reaction_max": [1.00, 0.70, 0.45, 0.30, 0.24],
	"aim_error": [5.6, 3.4, 2.1, 1.4, 1.0], ## degrees, before distance and movement penalties
	"turn_speed": [170.0, 240.0, 340.0, 450.0, 560.0], ## degrees per second at most
	"settle": [1.6, 2.4, 3.4, 4.6, 5.6], ## how quickly the error shrinks on a target
	"lead": [0.25, 0.55, 0.78, 0.92, 0.97], ## share of the correct lead on moving targets
	"head": [0.03, 0.08, 0.18, 0.30, 0.40],
	"cover": [0.10, 0.38, 0.65, 0.82, 0.92],
	"flank": [0.0, 0.12, 0.40, 0.60, 0.75],
	"ability": [0.30, 0.55, 0.78, 0.92, 0.98],
	"ultimate": [0.35, 0.55, 0.75, 0.92, 0.98], ## how good the moment must be before the ultimate is used
	"mistake": [0.28, 0.16, 0.08, 0.04, 0.02],
	"teamwork": [0.15, 0.40, 0.65, 0.85, 0.96],
	"dodge": [0.15, 0.40, 0.65, 0.82, 0.92],
	"think": [0.40, 0.30, 0.24, 0.19, 0.16], ## seconds between decisions
	"memory": [4.0, 6.0, 8.0, 10.0, 12.0],
	"sight": [55.0, 66.0, 78.0, 90.0, 100.0],
	"fov": [95.0, 104.0, 112.0, 118.0, 122.0],
	"hearing": [0.65, 0.85, 1.0, 1.1, 1.15],
}

var level := 1.0
var reaction_min := 0.0
var reaction_max := 0.0
var aim_error := 0.0
var turn_speed := 0.0
var settle := 0.0
var lead := 0.0
var head := 0.0
var cover := 0.0
var flank := 0.0
var ability := 0.0
var ultimate := 0.0
var mistake := 0.0
var teamwork := 0.0
var dodge := 0.0
var think := 0.0
var memory := 0.0
var sight := 0.0
var fov := 0.0
var hearing := 0.0


static func make(at_level: float) -> AIDifficulty:
	var d := AIDifficulty.new()
	d.level = clampf(at_level, 0.0, 4.0)
	var i := mini(int(d.level), 3)
	for k: String in LEVELS:
		d.set(k, lerpf(LEVELS[k][i], LEVELS[k][i + 1], d.level - i))
	return d


func label() -> String:
	return NAMES[roundi(level)]
