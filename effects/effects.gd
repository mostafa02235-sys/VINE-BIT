class_name Effects
extends Node3D
## Per-map effect hub. Every short-lived object is pooled here.

static var instance: Effects
var _orbs := ObjectPool.new()
var _bursts := ObjectPool.new()
var _numbers := ObjectPool.new()


func _enter_tree() -> void:
	instance = self


func _exit_tree() -> void:
	if instance == self:
		instance = null


func _ready() -> void:
	add_child(_orbs)
	add_child(_bursts)
	add_child(_numbers)
	_orbs.fill(12, func() -> Node3D: return FireOrb.new())
	_bursts.fill(10, func() -> Node3D: return ImpactBurst.new())
	_numbers.fill(14, func() -> Node3D: return DamageNumber.new())


func fire_orb(chest: Vector3, from: Vector3, dir: Vector3, speed: float, damage: float, shooter: Node3D, on_hit: Callable) -> void:
	(_orbs.take() as FireOrb).launch(chest, from, dir, speed, damage, shooter, on_hit)


func burst(pos: Vector3, color := Color(1, 0.35, 0.1), size := 1.0) -> void:
	(_bursts.take() as ImpactBurst).play(pos, color, size)


func number(pos: Vector3, amount: float, strong := false) -> void:
	(_numbers.take() as DamageNumber).play(pos, amount, strong)
