class_name Ability
extends Node
## Base class for every ability: primaries, abilities, passives and ultimates.
## Subclasses override the underscore methods. An ability that lasts sets `duration` in its data;
## `_start` / `_tick_active` / `_finish` then run, and `cancel()` always cleans up through `_finish`.

signal activated
signal ended

var data: AbilityData
var player: Player
var cooldown_left := 0.0
var active := false
var time_left := 0.0


func setup(ability_data: AbilityData, owner_player: Player) -> void:
	data = ability_data
	player = owner_player
	_on_setup()


func _physics_process(delta: float) -> void:
	if cooldown_left > 0.0:
		cooldown_left = 0.0 if player.cheats.no_cooldowns else maxf(cooldown_left - delta, 0.0)
	if active:
		time_left -= delta
		_tick_active(delta)
		if active and time_left <= 0.0:
			cancel()
	_tick(delta)


func can_activate() -> bool:
	if data.locked or active or not player.health.is_alive():
		return false
	return player.ultimate.is_ready() if data.is_ultimate else cooldown_left <= 0.0


func try_activate() -> bool:
	if not can_activate() or not _activate():
		return false
	if data.is_ultimate:
		player.ultimate.consume()
	cooldown_left = data.cooldown
	if data.duration > 0.0:
		active = true
		time_left = data.duration
		_start()
	activated.emit()
	player.ability_used.emit(self)
	if data.is_ultimate and not active:
		player.ultimate.frozen = false
	return true


## Ends a running ability early (death, hero switch, leaving the map) or on time. Safe to call twice.
func cancel() -> void:
	if not active:
		return
	active = false
	time_left = 0.0
	_finish()
	if data.is_ultimate:
		player.ultimate.frozen = false
	ended.emit()


func reset() -> void:
	cancel()
	cooldown_left = 0.0


func param(key: String, fallback: Variant) -> Variant:
	return data.params.get(key, fallback)


## Extra HUD meter, or {}: { label, value 0..1, text, color }.
func gauge() -> Dictionary: return {}
## Damage this hero deals passes through every ability; passives change it here.
func modify_outgoing(amount: float, _target: Node3D) -> float: return amount
func on_dealt(_amount: float, _target: Node3D, _eliminated: bool) -> void: pass
func on_damaged(_amount: float) -> void: pass

func _on_setup() -> void: pass
func _tick(_delta: float) -> void: pass
func _activate() -> bool: return false
func _start() -> void: pass
func _tick_active(_delta: float) -> void: pass
func _finish() -> void: pass
