class_name HeroData
extends Resource
## Everything that defines a hero. Add a new hero by creating one more .tres in characters/heroes.

@export var id := ""
@export var display_name := ""
@export var title := ""
@export_multiline var description := ""
@export var role := ""
@export var accent := Color.WHITE
@export var model: PackedScene
@export var max_health := 450.0
@export var walk_speed := 6.0
@export var sprint_speed := 9.0
@export var crouch_speed := 3.0
@export var jump_velocity := 7.6
@export var primary: AbilityData
## Slot 1, slot 2, ultimate.
@export var abilities: Array[AbilityData] = []
