class_name RicochetOrb
extends Ability
## One heavy orb that banks from enemy to enemy: up to 4 hits of 65 damage.


func _activate() -> bool:
	player.launch("heavy_orb", {
		"damage": param("damage", 65.0), "speed": param("speed", 34.0), "radius": 0.3,
		"bounces": int(param("max_hits", 4)) - 1, "bounce_range": param("bounce_range", 14.0),
	})
	player.visual.fire("ability", "BigThrow", 1.5)
	player.rig.add_shake(0.3)
	player.sound("ricochet", -1, 0.0, 38.0, "ability")
	return true
