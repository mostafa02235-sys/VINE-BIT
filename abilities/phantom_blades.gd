class_name PhantomBlades
extends Ability
## RAVEN ultimate: 12 s of giant energy swords; every swing sends a piercing 95-damage blade.


func _activate() -> bool:
	return true


func _start() -> void:
	player.effects.add("phantom_blades", data.display_name, data.duration, {"attack_speed": param("attack_speed", 1.35), "speed": param("speed", 1.25)}, Color("b46bff"))
	player.visual.set_phantom_blades(true)
	player.visual.fire("ability", "Transform", 1.2)
	player.screen_tint.emit(Color(0.07, 0.01, 0.17), data.duration)
	player.rig.add_shake(1.0)
	player.visual.start_aura(Color(0.62, 0.24, 1.0), data.duration)
	player.rig.ultimate_shot()
	Effects.instance.surface_impact(player.global_position, Vector3.UP, player.ground_surface(), 2.2, false)
	player.sound("ult_raven", 1, 0.0, 80.0, "ultimate")
	Effects.instance.burst(player.center(), Color(0.6, 0.2, 1.0), 2.8)
	Effects.instance.ring(player.global_position, Color(0.6, 0.2, 1.0), 7.0, 0.7)


func _finish() -> void:
	player.effects.remove("phantom_blades")
	player.visual.set_phantom_blades(false)
	player.visual.stop_aura()
	player.screen_tint.emit(Color.BLACK, 0.0)
