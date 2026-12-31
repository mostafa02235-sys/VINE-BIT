class_name HealthComponent
extends Node
## Health (and optional shield) pool shared by heroes, robots, barriers.

signal damaged(amount: float, from: Vector3)
signal healed(amount: float)
signal shield_broken
signal died
signal restored

@export var max_health := 100.0
var health := 100.0
var max_shield := 0.0
var shield := 0.0
var invulnerable := false
var infinite := false ## takes hits and reports damage, but never drops (DPS targets, training option)
var filters: Array[Callable] = [] ## each: func(amount, from) -> float; resistances register here


func setup(value: float, shield_value := 0.0) -> void:
	max_health = value
	health = value
	max_shield = shield_value
	shield = shield_value


func is_alive() -> bool:
	return health > 0.0


func ratio() -> float:
	return health / max_health


## Returns the damage really dealt.
func take_damage(amount: float, from := Vector3.ZERO) -> float:
	if not is_alive() or invulnerable or amount <= 0.0:
		return 0.0
	for f in filters:
		amount = f.call(amount, from)
	if amount <= 0.0:
		return 0.0
	if infinite:
		damaged.emit(amount, from)
		return amount
	if shield > 0.0:
		var s := minf(amount, shield)
		shield -= s
		damaged.emit(s, from)
		if shield <= 0.0:
			shield_broken.emit()
		return s
	var dealt := minf(amount, health)
	health -= dealt
	damaged.emit(dealt, from)
	if health <= 0.0:
		health = 0.0
		died.emit()
	return dealt


func heal(amount: float) -> float:
	if not is_alive() or amount <= 0.0:
		return 0.0
	var done := minf(amount, max_health - health)
	health += done
	if done > 0.0:
		healed.emit(done)
	return done


func restore() -> void:
	health = max_health
	shield = max_shield
	restored.emit()
