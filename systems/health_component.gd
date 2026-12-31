class_name HealthComponent
extends Node
## Health pool shared by heroes and targets.

signal damaged(amount: float, from: Vector3)
signal died
signal restored

@export var max_health := 100.0
var health := 100.0
var invulnerable := false


func setup(value: float) -> void:
	max_health = value
	health = value


func is_alive() -> bool:
	return health > 0.0


## Returns the damage really dealt.
func take_damage(amount: float, from := Vector3.ZERO) -> float:
	if not is_alive() or invulnerable or amount <= 0.0:
		return 0.0
	var dealt := minf(amount, health)
	health -= dealt
	damaged.emit(dealt, from)
	if health <= 0.0:
		died.emit()
	return dealt


func restore() -> void:
	health = max_health
	restored.emit()
