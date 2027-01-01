class_name AbsoluteShield
extends Ability
## NOVA ultimate: 7 m dome with 1500 HP for 12 s. Enemy attacks from outside hit the dome.

var dome: AbsoluteShieldDome


func _activate() -> bool:
	return true


func _start() -> void:
	dome = AbsoluteShieldDome.new()
	dome.setup(player.team, param("radius", 7.0), param("health", 1500.0))
	dome.owner_hero = player
	Effects.instance.add_child(dome)
	dome.global_position = player.global_position + Vector3.UP * 0.6
	dome.health.died.connect(cancel)
	player.effects.add("absolute_shield", data.display_name, data.duration, {}, Color("ff7fb8"))
	player.visual.fire("ability", "Transform", 1.2)
	player.screen_tint.emit(Color(0.2, 0.01, 0.09), 1.2)
	player.rig.add_shake(0.8)
	player.visual.start_aura(Color(1.0, 0.32, 0.66), data.duration)
	player.rig.ultimate_shot()
	Effects.instance.ring(player.global_position, Color(1, 0.35, 0.7), 8.0, 0.8)
	player.sound("ult_nova", 0, 0.0, 80.0, "ultimate")


func _finish() -> void:
	player.effects.remove("absolute_shield")
	player.visual.stop_aura()
	if is_instance_valid(dome):
		dome.close()
	dome = null


func gauge() -> Dictionary:
	if not active or not is_instance_valid(dome):
		return {}
	return {"label": "Shield", "value": dome.health.ratio(), "text": str(ceili(dome.health.health)), "color": Color("ff5aa5")}


func _exit_tree() -> void:
	if is_instance_valid(dome):
		dome.queue_free()
