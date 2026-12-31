class_name Ability
extends Node
## Base class for every ability. Subclasses override `_activate` (and optionally `can_activate`).

signal activated
signal cooldown_changed(left: float, total: float)

var data: AbilityData
var player: Player
var cooldown_left := 0.0


func setup(ability_data: AbilityData, owner_player: Player) -> void:
	data = ability_data
	player = owner_player
	_on_setup()


func _physics_process(delta: float) -> void:
	if cooldown_left > 0.0:
		cooldown_left = maxf(cooldown_left - delta, 0.0)
		cooldown_changed.emit(cooldown_left, data.cooldown)
	_tick(delta)


func can_activate() -> bool:
	return not data.locked and cooldown_left <= 0.0 and player.health.is_alive()


func try_activate() -> bool:
	if not can_activate():
		return false
	if _activate():
		cooldown_left = data.cooldown
		activated.emit()
		return true
	return false


func param(key: String, fallback: Variant) -> Variant:
	return data.params.get(key, fallback)


func _on_setup() -> void: pass
func _tick(_delta: float) -> void: pass
func _activate() -> bool: return false
func reset() -> void: cooldown_left = 0.0
