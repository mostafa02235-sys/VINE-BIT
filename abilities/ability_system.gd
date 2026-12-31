class_name AbilitySystem
extends Node
## Instantiates and drives the abilities described by a HeroData.

var primary: Ability
var passive: Ability
var slots: Array[Ability] = []


func setup(hero: HeroData, player: Player) -> void:
	primary = _make(hero.primary, player)
	passive = _make(hero.passive, player)
	for a in hero.abilities:
		slots.append(_make(a, player))


func _make(d: AbilityData, player: Player) -> Ability:
	var a: Ability = d.behaviour.new() if d.behaviour else Ability.new()
	a.name = d.id
	add_child(a)
	a.setup(d, player)
	return a


func all() -> Array[Ability]:
	var out: Array[Ability] = [primary, passive]
	out.append_array(slots)
	return out


func ultimate() -> Ability:
	return slots[-1]


func process_input(input: PlayerInput) -> void:
	for i in slots.size():
		if input.take_ability(i):
			slots[i].try_activate()


## Stops everything that is running, without touching cooldowns.
func cancel_all() -> void:
	for a in all():
		a.cancel()


func reset() -> void:
	for a in all():
		a.reset()
