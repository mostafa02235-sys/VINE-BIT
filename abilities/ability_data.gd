class_name AbilityData
extends Resource
## Static description of an ability. `behaviour` is the Ability script that runs it.

@export var id := ""
@export var display_name := ""
@export_multiline var description := ""
@export var icon: Texture2D
@export var cooldown := 0.0
@export var duration := 0.0
@export var is_ultimate := false
@export var locked := false
@export var behaviour: GDScript
## Free-form tuning values used by the behaviour script.
@export var params := {}
