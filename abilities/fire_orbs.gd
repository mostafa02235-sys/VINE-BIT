class_name FireOrbs
extends MagazineWeapon
## STRIKER primary: flaming billiard orbs, 4 per second.


func unlimited() -> bool:
	return super() or player.effects.has("shadow_ghost")


func _shoot() -> void:
	var ghost := player.effects.has("shadow_ghost")
	player.launch("shadow_orb" if ghost else "orb", {
		"damage": param("ghost_damage", 55.0) if ghost else param("damage", 35.0),
		"speed": param("speed", 58.0),
	})
	player.visual.fire("attack")
	player.sound("fire_orb", -4, 0.07, 46.0, "shot")
