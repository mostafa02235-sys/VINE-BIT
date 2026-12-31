class_name StatusEffects
extends Node
## Timed buffs and debuffs. Modifiers multiply together; an effect with the same id is refreshed.

signal changed

class Effect:
	var id := ""
	var name := ""
	var left := 0.0
	var total := 0.0
	var mods := {}
	var color := Color.WHITE
	var positive := true

var active: Array[Effect] = []


func add(id: String, label: String, seconds: float, mods: Dictionary, color := Color.WHITE, positive := true) -> void:
	remove(id)
	var e := Effect.new()
	e.id = id
	e.name = label
	e.left = seconds
	e.total = seconds
	e.mods = mods
	e.color = color
	e.positive = positive
	active.append(e)
	changed.emit()


func remove(id: String) -> void:
	for e in active:
		if e.id == id:
			active.erase(e)
			changed.emit()
			return


func has(id: String) -> bool:
	return active.any(func(e: Effect) -> bool: return e.id == id)


## Product of one modifier over all effects: speed, damage_dealt, damage_taken, attack_speed.
func factor(key: String) -> float:
	var f := 1.0
	for e in active:
		f *= float(e.mods.get(key, 1.0))
	return f


func clear() -> void:
	if not active.is_empty():
		active.clear()
		changed.emit()


func _physics_process(delta: float) -> void:
	for i in range(active.size() - 1, -1, -1):
		active[i].left -= delta
		if active[i].left <= 0.0:
			active.remove_at(i)
			changed.emit()
