class_name UltimateMeter
extends Node
## Ultimate charge, 0–100 %. Requirements come from HeroData.

signal changed(percent: float)
signal ready_to_use

var percent := 0.0
var frozen := false ## no charge is gained while the ultimate runs
var _damage_needed := 1400.0
var _elim_bonus := 8.0
var _passive := 0.8


func setup(hero: HeroData) -> void:
	_damage_needed = hero.ult_damage_required
	_elim_bonus = hero.ult_elimination_bonus
	_passive = hero.ult_passive_per_second
	percent = 0.0
	frozen = false
	changed.emit(percent)


func add(amount: float) -> void:
	if frozen or percent >= 100.0 or amount <= 0.0:
		return
	percent = clampf(percent + amount, 0.0, 100.0)
	changed.emit(percent)
	if percent >= 100.0:
		ready_to_use.emit()


func add_damage(damage: float) -> void:
	add(damage / _damage_needed * 100.0)


func add_elimination() -> void:
	add(_elim_bonus)


func is_ready() -> bool:
	return percent >= 100.0 and not frozen


func consume() -> void:
	percent = 0.0
	frozen = true
	changed.emit(percent)


func _physics_process(delta: float) -> void:
	add(_passive * delta)
