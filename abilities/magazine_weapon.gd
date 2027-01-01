class_name MagazineWeapon
extends Ability
## Primary with a magazine: hold to fire, automatic or manual recharge.

signal ammo_changed(ammo: int, max_ammo: int)
signal recharge_started(time: float)
signal recharge_finished

var max_ammo := 10
var ammo := 10
var recharge_time := 1.8
var recharge_left := 0.0
var _interval := 0.25
var _since_shot := 10.0
var _dry := 0.0


func _on_setup() -> void:
	max_ammo = param("ammo", 10)
	recharge_time = param("recharge_time", 1.8)
	_interval = 1.0 / float(param("shots_per_second", 4.0))
	ammo = max_ammo


func is_recharging() -> bool:
	return recharge_left > 0.0


func unlimited() -> bool:
	return player.cheats.infinite_ammo


## Seconds between shots right now, with attack-speed bonuses.
func interval() -> float:
	return _interval / player.effects.factor("attack_speed") / player.passive_attack_speed()


func _tick(delta: float) -> void:
	_since_shot += delta
	_dry = maxf(_dry - delta, 0.0)
	if recharge_left > 0.0:
		recharge_left -= delta
		if recharge_left <= 0.0:
			_fill()
			player.sound("recharged", -6, 0.0, 0.0, "")


func _fill() -> void:
	recharge_left = 0.0
	ammo = max_ammo
	ammo_changed.emit(ammo, max_ammo)
	recharge_finished.emit()


func start_recharge() -> bool:
	if is_recharging() or ammo >= max_ammo or not player.health.is_alive():
		return false
	recharge_left = recharge_time
	recharge_started.emit(recharge_time)
	player.visual.fire("recharge", "", player.visual.clip_length("recharge") / recharge_time)
	player.sound("recharge", -8, 0.0, 12.0, "reload")
	return true


func hold(_delta: float) -> void:
	if unlimited() and is_recharging():
		_fill()
	if is_recharging():
		return
	if ammo <= 0:
		if _dry <= 0.0:
			_dry = 0.4
			player.sound("empty", -6, 0.0, 0.0, "")
		start_recharge()
		return
	if _since_shot >= interval() - 0.0001:
		try_activate()


func release() -> void:
	pass


func _activate() -> bool:
	# carry the remainder so the average rate is exact on a 60 Hz tick
	_since_shot = clampf(_since_shot - interval(), 0.0, 0.0166)
	if not unlimited():
		ammo -= 1
		ammo_changed.emit(ammo, max_ammo)
	_shoot()
	player.on_shot()
	if ammo == 0:
		start_recharge()
	return true


func _shoot() -> void:
	pass


func reset() -> void:
	super()
	if is_recharging():
		player.visual.stop("recharge")
	_fill()
