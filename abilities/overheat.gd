class_name Overheat
extends Ability
## STRIKER passive: every hit adds 2 % attack speed up to 20 %; lost after 4 s without a hit.

var stacks := 0
var _since := 0.0


func attack_speed() -> float:
	return 1.0 + stacks * float(param("per_hit", 0.02))


func on_dealt(_amount: float, _target: Node3D, _eliminated: bool) -> void:
	_since = 0.0
	stacks = mini(stacks + 1, int(param("max_stacks", 10)))


func _tick(delta: float) -> void:
	_since += delta
	if stacks > 0 and _since >= float(param("reset_time", 4.0)):
		stacks = 0


func gauge() -> Dictionary:
	return {"label": "Overheat", "value": stacks / float(param("max_stacks", 10)), "text": "+%d%%" % (stacks * 2), "color": Color("ff6a2b")}


func reset() -> void:
	super()
	stacks = 0
