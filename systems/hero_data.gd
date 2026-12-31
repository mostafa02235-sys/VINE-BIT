class_name HeroData
extends Resource
## Everything that defines a hero. Add a new hero by creating one more .tres in characters/heroes.

@export var id := ""
@export var display_name := ""
@export var title := ""
@export_multiline var description := ""
@export var role := ""
@export var accent := Color.WHITE
@export var portrait: Texture2D
@export_group("Model")
@export var model: PackedScene
@export var extra_animations: PackedScene
@export var model_scale := 1.0
@export var weapon := "orbs" ## orbs, bow, blaster, blades – picks the weapon rig in HeroVisual
## Clip names: aim, attack, recharge, stance (upper body pose kept at all times, optional).
@export var clips := {}
@export var emotes: Array = [] ## clip names; a PackedStringArray arrives empty in exported builds
@export var lobby_clip := "Idle"
@export var idles: Array = ["IdleFoldArms"] ## variations while standing still in a match
## Movement personality: lean, sway (hip roll), weight (response), recoil.
@export var movement := {}
@export var proportions := {} ## bone -> scale, gives each hero its own build
@export var lobby_light := 1.0 ## bright costumes need less stage light
@export var first_person_offset := Vector3(0.07, -1.72, 0.2)
@export var hit_radius := 0.36
@export var hit_height := 1.8
@export_group("Stats")
@export var max_health := 450.0
@export var walk_speed := 6.0
@export var sprint_speed := 9.0
@export var crouch_speed := 3.0
@export var jump_velocity := 7.6
@export_range(0, 10) var damage_rating := 5
@export_range(0, 10) var mobility_rating := 5
@export_range(1, 3) var difficulty := 1
@export_group("Abilities")
@export var primary: AbilityData
## Slot 1, slot 2, ultimate.
@export var abilities: Array[AbilityData] = []
@export var passive: AbilityData
@export_group("Ultimate charge")
@export var ult_damage_required := 1400.0
@export var ult_elimination_bonus := 8.0
@export var ult_passive_per_second := 0.8
