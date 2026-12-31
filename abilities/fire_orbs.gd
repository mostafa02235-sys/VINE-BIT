class_name FireOrbs
extends Ability
## Primary attack: rapid fire-orb throws from a 10-shot charge.

signal ammo_changed(ammo: int, max_ammo: int)
signal recharge_started(time: float)
signal recharge_finished
signal hit(amount: float, eliminated: bool)

var max_ammo := 10
var ammo := 10
var recharge_time := 1.8
var recharge_left := 0.0
var _interval := 0.28
var _since_shot := 10.0
var _dry := 0.0


func _on_setup() -> void:
	max_ammo = param("ammo", 10)
	recharge_time = param("recharge_time", 1.8)
	_interval = param("fire_interval", 0.28)
	ammo = max_ammo


func is_recharging() -> bool:
	return recharge_left > 0.0


func _tick(delta: float) -> void:
	_since_shot += delta
	_dry = maxf(_dry - delta, 0.0)
	if recharge_left > 0.0:
		recharge_left -= delta
		if recharge_left <= 0.0:
			recharge_left = 0.0
			ammo = max_ammo
			ammo_changed.emit(ammo, max_ammo)
			recharge_finished.emit()
			Sfx.play("recharged", -6)


func start_recharge() -> bool:
	if is_recharging() or ammo >= max_ammo or not player.health.is_alive():
		return false
	recharge_left = recharge_time
	recharge_started.emit(recharge_time)
	Sfx.play("recharge", -8)
	return true


## Called every physics frame while the trigger is held.
func hold() -> void:
	if is_recharging():
		return
	if ammo <= 0:
		if _dry <= 0.0:
			_dry = 0.4
			Sfx.play("empty", -6)
		start_recharge()
		return
	if _since_shot >= _interval:
		try_activate()


func _activate() -> bool:
	_since_shot = 0.0
	ammo -= 1
	ammo_changed.emit(ammo, max_ammo)
	var origin := player.muzzle_position()
	var dir := (player.aim_point() - origin).normalized()
	var chest := player.global_position + Vector3.UP * player.eye_height() * 0.85
	Effects.instance.fire_orb(chest, origin, dir, param("speed", 58.0), param("damage", 35.0), player, _on_hit)
	Sfx.play("fire_orb", -4, 0.07)
	GameState.add_stat("shots")
	if ammo == 0:
		start_recharge()
	return true


func _on_hit(amount: float, eliminated: bool) -> void:
	GameState.add_stat("hits")
	GameState.add_stat("damage", int(amount))
	hit.emit(amount, eliminated)


func reset() -> void:
	super()
	ammo = max_ammo
	recharge_left = 0.0
	ammo_changed.emit(ammo, max_ammo)
	recharge_finished.emit()
