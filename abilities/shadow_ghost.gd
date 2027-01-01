class_name ShadowGhost
extends Ability
## STRIKER ultimate: ten seconds as a shadow. Faster, tougher, endless 55-damage orbs.


func _activate() -> bool:
	return true


func _start() -> void:
	player.effects.add("shadow_ghost", data.display_name, data.duration, {"speed": param("speed", 1.6), "damage_taken": param("damage_taken", 0.5)}, Color("ff2b2b"))
	player.visual.set_shadow_form(true)
	player.visual.fire("full", "PowerUp", 1.3)
	player.screen_tint.emit(Color(0.16, 0.0, 0.005), data.duration)
	player.rig.add_shake(1.0)
	player.sound("ult_striker", 2, 0.0, 80.0, "ultimate")
	Effects.instance.burst(player.center(), Color(0.7, 0.02, 0.05), 3.0)
	Effects.instance.ring(player.global_position, Color(1, 0.08, 0.08), 6.0, 0.6)
	player.visual.start_aura(Color(1.0, 0.06, 0.05), data.duration)
	player.rig.ultimate_shot()
	Effects.instance.surface_impact(player.global_position, Vector3.UP, player.ground_surface(), 2.0, false)
	(player.abilities.primary as MagazineWeapon)._fill()


func _tick_active(_delta: float) -> void:
	# the shadow leaves copies of itself only while it moves fast
	if Vector2(player.velocity.x, player.velocity.z).length() > 4.0 and not player.rig.first_person:
		player.visual.trail_ghosts(0.12, Color(0.9, 0.02, 0.04))


func _finish() -> void:
	player.effects.remove("shadow_ghost")
	player.visual.set_shadow_form(false)
	player.visual.stop_aura()
	player.screen_tint.emit(Color.BLACK, 0.0)
	if player.health.is_alive():
		player.sound("ult_end", -4, 0.0, 80.0, "ultimate")
		Effects.instance.burst(player.center(), Color(0.5, 0.05, 0.08), 1.6)
