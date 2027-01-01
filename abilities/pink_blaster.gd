class_name PinkBlaster
extends MagazineWeapon
## NOVA primary: 30 damage, exactly 10 shots, 5 per second, 1.5 s reload.


func _shoot() -> void:
	player.launch("bolt", {"damage": param("damage", 30.0), "speed": param("speed", 75.0), "radius": 0.1})
	player.visual.fire("attack")
	player.sound("blaster", -5, 0.06, 46.0, "shot")
