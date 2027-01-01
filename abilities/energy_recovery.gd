class_name EnergyRecovery
extends Ability
## NOVA passive: 15 HP per second after 5 s without taking damage.

var _calm := 0.0
var _shown := 0.0


func on_damaged(_amount: float) -> void:
	_calm = 0.0


func _tick(delta: float) -> void:
	_calm += delta
	if _calm < float(param("delay", 5.0)) or not player.health.is_alive() or player.health.health >= player.health.max_health:
		_shown = 0.0
		return
	var done := player.health.heal(float(param("per_second", 15.0)) * delta)
	_shown += done
	if Combat.recorder:
		Combat.recorder.on_heal(player, done)
	if _shown >= float(param("per_second", 15.0)):
		if player.team == 0:
			Effects.instance.number(player.center() + Vector3.UP * 0.9, "+%d" % roundi(_shown), Combat.COLOR_HEAL, false)
		_shown = 0.0


func reset() -> void:
	super()
	_calm = 0.0
