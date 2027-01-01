class_name AINavigation
extends RefCounted
## Gets a bot from A to B: asks the navigation mesh for a route, follows it, uses jump and drop
## links, keeps distance to other heroes, and notices when it is not getting anywhere.

var bot: AIController
var goal := Vector3.INF
var path := PackedVector3Array()
var links: Array[bool] = [] ## true where the segment after this point is a link
var index := 0
var arrived := true
var failed := false ## the goal cannot be reached; the controller must pick another one
var direction := Vector3.ZERO ## wanted world direction this tick
var local_goal := Vector3.INF ## short straight move inside a fight, overrides the route
var remaining := 0.0
var stuck_stage := 0
var _tolerance := 1.0
var _pending := false
var _asked := -10.0
var _still := 0.0
var _stuck_at := INF ## distance to the goal when the trouble began
var _stuck_index := 0
var _detour_side := 1.0
var _progress_at := Vector3.ZERO
var _check := 0.0
var _side := 1.0
var _nudge := 0.0
var _avoid := Vector3.ZERO
var _avoid_t := 0.0
var _linking := Vector3.INF


func _init(owner: AIController) -> void:
	bot = owner


func go(to: Vector3, tolerance := 1.0) -> void:
	local_goal = Vector3.INF
	_tolerance = tolerance
	if goal != Vector3.INF and goal.distance_to(to) < 1.2 and not failed and (not arrived or flat(bot.hero.global_position - to) < tolerance + 0.4):
		return
	goal = to
	failed = false
	arrived = false
	stuck_stage = 0
	_request()


static func flat(v: Vector3) -> float:
	return Vector2(v.x, v.z).length()


func stop() -> void:
	goal = Vector3.INF
	path = PackedVector3Array()
	arrived = true
	local_goal = Vector3.INF
	direction = Vector3.ZERO


## Short sidestep in a fight. The caller has checked the point with director.walkable().
func step_to(p: Vector3) -> void:
	local_goal = p


func _request(via: Array[Vector3] = []) -> void:
	_pending = true
	_asked = bot.now()
	bot.director.request_path(bot, bot.hero.global_position, goal, via)


## Answer from the director's queue.
func set_path(points: PackedVector3Array, link_flags: Array[bool]) -> void:
	_pending = false
	if goal == Vector3.INF:
		return
	if points.size() < 2 or flat(points[-1] - goal) > 2.5 + _tolerance:
		if bot.hero.is_on_floor():
			failed = true
			bot.director.stats.unreachable += 1
		return
	path = points
	links = link_flags
	index = 1
	_stuck_index = 0 # corners of the new route count as progress
	_linking = Vector3.INF
	_still = 0.0
	_progress_at = bot.hero.global_position


func update(delta: float) -> void:
	var me := bot.hero.global_position
	direction = Vector3.ZERO
	if local_goal != Vector3.INF:
		var d := local_goal - me
		d.y = 0
		if d.length() < 0.45:
			local_goal = Vector3.INF
		else:
			direction = d.normalized()
			_watch(delta, me)
		_apply_avoidance(delta, me)
		return
	if goal == Vector3.INF or arrived or failed:
		_apply_avoidance(delta, me)
		return
	if flat(goal - me) < _tolerance and absf(goal.y - me.y) < 2.0:
		arrived = true
		path = PackedVector3Array()
		return
	if path.is_empty():
		if not _pending and bot.now() - _asked > 1.0:
			_request()
		return
	# advance over reached corners
	while index < path.size() - 1 and flat(path[index] - me) < (0.35 if links[index] else 0.65) and absf(path[index].y - me.y) < 1.6:
		if links[index]:
			_linking = path[index + 1]
			if _linking.y - path[index].y > -0.9 and bot.hero.is_on_floor():
				bot.hero.input.press_jump()
		else:
			_linking = Vector3.INF
		index += 1
	var to := path[index] - me
	to.y = 0
	if to.length() > 0.05:
		direction = to.normalized()
	# round the corner a little instead of turning on the spot
	if index < path.size() - 1 and not links[index] and _linking == Vector3.INF and to.length() < 1.6:
		var next := path[index + 1] - path[index]
		next.y = 0
		if next.length() > 0.3:
			direction = (direction + next.normalized() * (1.0 - to.length() / 1.6) * 0.45).normalized()
	remaining = to.length()
	for i in range(index, path.size() - 1):
		remaining += path[i].distance_to(path[i + 1])
	# pushed off the route: ask again
	if bot.now() - _asked > 2.5 and index > 0 and _linking == Vector3.INF and bot.hero.is_on_floor():
		var on := Geometry3D.get_closest_point_to_segment(me, path[index - 1], path[index])
		if flat(on - me) > 2.6 or absf(on.y - me.y) > 2.2:
			_request()
	if _nudge > 0.0: # local repositioning after getting caught on something
		_nudge -= delta
		direction = (direction * 0.25 + direction.cross(Vector3.UP) * _side).normalized()
	_apply_avoidance(delta, me)
	_watch(delta, me)


## Detects a bot that wants to move but does not, and escalates:
## hop, step sideways, other route, give up this destination.
func _watch(delta: float, me: Vector3) -> void:
	if bot.hero.active_motion():
		_still = 0.0
		return
	_check += delta
	if _check < 0.25:
		return
	var moved := flat(me - _progress_at)
	_progress_at = me
	_still = _still + _check if moved < 0.22 else 0.0
	_check = 0.0
	if _still < 0.45:
		# only real progress counts: shuffling sideways in front of a wall is still being stuck
		if stuck_stage > 0 and (local_goal != Vector3.INF or goal == Vector3.INF or flat(goal - me) < _stuck_at - 1.5 or index > _stuck_index + 1):
			stuck_stage = 0
		return
	_still = 0.0
	if stuck_stage == 0:
		_stuck_at = flat(goal - me) if goal != Vector3.INF else INF
		_stuck_index = index
	stuck_stage += 1
	if local_goal != Vector3.INF:
		local_goal = Vector3.INF
		return
	match stuck_stage:
		1:
			bot.director.stats.stuck += 1
			if bot.director.hop_helps(bot.hero, direction):
				bot.hero.input.press_jump()
			else:
				_side = -_side
				_nudge = 0.45
		2:
			_side = -_side
			_nudge = 0.6
			bot.hero.input.press_jump()
		3, 4:
			bot.director.stats.rerouted += 1
			_request(_detour(me))
		_:
			bot.director.stats.gave_up += 1
			failed = true
			stuck_stage = 0


## Something stands on the route that the navigation mesh does not know (a barrier, a parked drone):
## look left and right for a spot from which the way ahead is open again.
func _detour(me: Vector3) -> Array[Vector3]:
	var ahead := goal - me
	if index < path.size():
		ahead = path[index] - me
	ahead.y = 0
	ahead = ahead.normalized()
	# second try: the other side
	var first := _detour_side if stuck_stage == 3 else -_detour_side
	for reach: float in [5.0, 9.0, 14.0]:
		for side: float in [first, -first]:
			var p := bot.director.snap(me - ahead * 1.0 + ahead.cross(Vector3.UP) * side * reach)
			if flat(p - me) < reach * 0.6 or absf(p.y - me.y) > 2.0:
				continue
			var eye := Vector3.UP * 0.9
			var inner := p - ahead.cross(Vector3.UP) * side * 0.6
			if bot.director.clear_line(me + eye, p + eye) and bot.director.clear_line(p + eye, p + eye + ahead * 6.0) and bot.director.clear_line(inner + eye, inner + eye + ahead * 6.0):
				# past the obstacle first, then on to the goal
				return [p, bot.director.snap(p + ahead * 5.0)]
	var any := Vector3(bot.rng.randf_range(-1, 1), 0, bot.rng.randf_range(-1, 1)).normalized() * 9.0
	return [bot.director.snap(me + any)]


## Steering away from other heroes: team-mates always, enemies only when almost touching.
func _apply_avoidance(delta: float, me: Vector3) -> void:
	_avoid_t -= delta
	if _avoid_t <= 0.0:
		_avoid_t = 0.12
		_avoid = Vector3.ZERO
		for o: Node3D in bot.director.near(me, 2.6):
			if o == bot.hero:
				continue
			if o.team != bot.hero.team and bot.hero.hero.weapon == "blades":
				continue
			var d := me - o.global_position
			d.y = 0
			var l := maxf(d.length(), 0.05)
			if l < 2.4:
				_avoid += d / l * (1.0 - l / 2.4)
				# somebody in the way: pass on the right
				if direction != Vector3.ZERO and direction.dot(-d / l) > 0.6:
					_avoid += direction.cross(Vector3.UP) * 0.55
	if _avoid != Vector3.ZERO and _linking == Vector3.INF:
		if direction != Vector3.ZERO:
			direction = (direction + _avoid * 0.9).normalized()
		elif _avoid.length() > 0.45:
			direction = _avoid.normalized() * 0.6


func reset() -> void:
	stop()
	failed = false
	_pending = false
	stuck_stage = 0
	_still = 0.0
	_nudge = 0.0
	_linking = Vector3.INF
