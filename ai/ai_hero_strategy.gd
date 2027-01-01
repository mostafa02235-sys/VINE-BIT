class_name AIHeroStrategy
extends RefCounted
## What is special about playing one hero. Subclasses live in ai/strategies.

var bot: AIController


static func make(owner: AIController) -> AIHeroStrategy:
	var s: AIHeroStrategy = {"striker": StrikerStrategy, "hawk": HawkStrategy, "nova": NovaStrategy, "raven": RavenStrategy}.get(owner.hero.hero.id, AIHeroStrategy).new()
	s.bot = owner
	return s


## Preferred distances: too close, ideal, too far.
func ranges() -> Vector3:
	return base_ranges() * Vector3(bot.personality.range, bot.personality.range, 1.0)


func base_ranges() -> Vector3: return Vector3(6, 15, 30)
func weapon() -> Dictionary: return {"speed": 58.0, "gravity": 0.0}
func target_bonus(_t: AIMemory.Track) -> float: return 0.0
## Possible ability uses right now: {slot, score 0..1+, mode self|dir|point|target, why, ...}.
func options() -> Array[Dictionary]: return []
## Extra wish for a goal, added to the controller's own scores.
func goal_bonus(_goal: String) -> float: return 0.0


# ------------------------------------------------------------------ helpers
func grouped(at: Vector3, radius: float) -> int:
	var n := 0
	for t in bot.memory.known(bot.now(), 1.5):
		if t.pos.distance_to(at) < radius:
			n += 1
	return n


func visible_within(radius: float) -> int:
	var n := 0
	for t in bot.memory.visible_tracks():
		if t.pos.distance_to(bot.hero.global_position) < radius:
			n += 1
	return n


func nearest_visible() -> float:
	var d := INF
	for t in bot.memory.visible_tracks():
		d = minf(d, t.pos.distance_to(bot.hero.global_position))
	return d


func health() -> float:
	return bot.hero.health.ratio()


## Direction away from the known enemies that has free ground, for escapes.
func escape(distance: float) -> Vector3:
	var me := bot.hero.global_position
	var away := Vector3.ZERO
	for t in bot.memory.known(bot.now(), 3.0):
		var d := me - t.pos
		d.y = 0
		away += d.normalized() / maxf(d.length(), 3.0)
	if away == Vector3.ZERO:
		return Vector3.ZERO
	away = away.normalized()
	for a: float in [0.0, 0.7, -0.7, 1.3, -1.3]:
		var d := away.rotated(Vector3.UP, a)
		if bot.director.walkable(me, me + d * distance * 0.6) != Vector3.INF:
			return d
	return Vector3.ZERO
