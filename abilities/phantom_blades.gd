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
	Sfx.play("ult_raven", 1)
	Effects.instance.burst(player.center(), Color(0.6, 0.2, 1.0), 2.8)
	Effects.instance.ring(player.global_position, Color(0.6, 0.2, 1.0), 7.0, 0.7)


func _finish() -> void:
	player.effects.remove("phantom_blades")
	player.visual.set_phantom_blades(false)
	player.screen_tint.emit(Color.BLACK, 0.0)
