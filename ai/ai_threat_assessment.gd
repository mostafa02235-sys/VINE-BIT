class_name AIThreatAssessment
extends RefCounted
## Turns what the bot knows into numbers: how dangerous is one enemy, how hot is a place,
## who would win the fight nearby.

const ULTIMATES := ["shadow_ghost", "perfect_aim", "absolute_shield", "phantom_blades"]
var bot: AIController
var outnumbered := 0.0 ## enemies minus allies nearby
var pressure := 0.0 ## 0..1 how much trouble the bot is in
var close_enemies := 0


func _init(owner: AIController) -> void:
	bot = owner


static func reach(weapon: String) -> float:
	return {"orbs": 34.0, "bow": 75.0, "blaster": 34.0, "blades": 7.0}.get(weapon, 30.0)


func of(t: AIMemory.Track) -> float:
	var dist := t.pos.distance_to(bot.hero.global_position)
	var v := clampf(1.25 - dist / (reach(t.who.hero.weapon) * 1.3), 0.05, 1.0)
	if t.visible:
		if ULTIMATES.any(func(u: String) -> bool: return t.who.effects.has(u)):
			v += 0.5
		# looking at me?
		var facing: Vector3 = -t.who.rig.look_basis().z
		if facing.dot((bot.hero.center() - t.who.center()).normalized()) > 0.94:
			v += 0.25
	return v


func update() -> void:
	var now := bot.now()
	var here := bot.hero.global_position
	close_enemies = 0
	var danger := 0.0
	for t in bot.memory.known(now, 3.5):
		if t.pos.distance_to(here) < 30.0:
			close_enemies += 1
		danger += of(t) * (1.0 if t.visible else 0.45)
	var friends := 0
	for a: Node3D in bot.director.allies_of(bot.hero):
		if a.global_position.distance_to(here) < 24.0:
			friends += 1
	outnumbered = close_enemies - friends - 1.0
	var hurt := bot.memory.recent_damage(now, 2.0) / bot.hero.health.max_health
	var low := 1.0 - bot.hero.health.ratio()
	pressure = clampf(danger * 0.28 + hurt * 1.3 + low * low * 0.75 + maxf(outnumbered, 0.0) * 0.14, 0.0, 1.6)


## How exposed a point is to the enemies the bot knows about (0 = none of them can reach it).
func exposure(at: Vector3) -> float:
	var sum := 0.0
	for t in bot.memory.known(bot.now(), 5.0):
		if bot.director.take_rays(1) and bot.director.clear_line(at + Vector3.UP * 1.2, t.pos + Vector3.UP * 1.5):
			sum += of(t)
	return sum
