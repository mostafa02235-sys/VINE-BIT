class_name AbilitySystem
extends Node
## Instantiates and drives the abilities described by a HeroData.

var primary: Ability
var slots: Array[Ability] = []


func setup(hero: HeroData, player: Player) -> void:
	primary = _make(hero.primary, player)
	for a in hero.abilities:
		slots.append(_make(a, player))


func _make(d: AbilityData, player: Player) -> Ability:
	var a: Ability = d.behaviour.new() if d.behaviour else Ability.new()
	a.name = d.id
	add_child(a)
	a.setup(d, player)
	return a


func process_input(input: PlayerInput) -> void:
	for i in slots.size():
		if input.take_ability(i):
			slots[i].try_activate()


func reset() -> void:
	primary.reset()
	for s in slots:
		s.reset()
