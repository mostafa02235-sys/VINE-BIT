class_name AIPersonality
extends RefCounted
## Temperament of one bot. Values are 0..1 unless noted and get a small random shift per bot.

const TYPES := {
	"aggressive": {"aggression": 0.88, "confidence": 0.80, "teamwork": 0.40, "risk": 0.80, "patience": 0.25, "abilities": 0.85, "range": 0.80, "flanking": 0.35},
	"defensive": {"aggression": 0.35, "confidence": 0.50, "teamwork": 0.72, "risk": 0.28, "patience": 0.75, "abilities": 0.60, "range": 1.08, "flanking": 0.10},
	"tactical": {"aggression": 0.55, "confidence": 0.62, "teamwork": 0.65, "risk": 0.45, "patience": 0.70, "abilities": 0.72, "range": 1.00, "flanking": 0.55},
	"cautious": {"aggression": 0.25, "confidence": 0.40, "teamwork": 0.55, "risk": 0.15, "patience": 0.85, "abilities": 0.50, "range": 1.20, "flanking": 0.15},
	"supportive": {"aggression": 0.42, "confidence": 0.55, "teamwork": 0.95, "risk": 0.40, "patience": 0.60, "abilities": 0.72, "range": 1.00, "flanking": 0.05},
	"flanker": {"aggression": 0.68, "confidence": 0.66, "teamwork": 0.35, "risk": 0.62, "patience": 0.50, "abilities": 0.75, "range": 0.90, "flanking": 0.95},
	"balanced": {"aggression": 0.55, "confidence": 0.60, "teamwork": 0.60, "risk": 0.50, "patience": 0.50, "abilities": 0.68, "range": 1.00, "flanking": 0.30},
}
const NAMES := {"aggressive": "Aggressive", "defensive": "Defensive", "tactical": "Tactical", "cautious": "Cautious", "supportive": "Supportive", "flanker": "Flanker", "balanced": "Balanced"}

var type := "balanced"
var aggression := 0.5
var confidence := 0.5
var teamwork := 0.5
var risk := 0.5
var patience := 0.5
var abilities := 0.5 ## how readily abilities are spent
var flanking := 0.3
var range := 1.0 ## multiplier on the hero's preferred distance
var accuracy := 1.0 ## multiplier on aiming error, small spread around 1
var reaction := 1.0 ## multiplier on reaction time


static func make(kind: String, rng: RandomNumberGenerator) -> AIPersonality:
	var p := AIPersonality.new()
	p.type = kind if TYPES.has(kind) else TYPES.keys()[rng.randi() % TYPES.size()]
	for k: String in TYPES[p.type]:
		var v: float = TYPES[p.type][k]
		p.set(k, clampf(v + rng.randf_range(-0.10, 0.10), 0.05, 1.25))
	p.accuracy = rng.randf_range(0.88, 1.14)
	p.reaction = rng.randf_range(0.94, 1.06)
	return p
