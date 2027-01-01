class_name Deflect
extends Ability
## Cross both swords for 2.5 s: projectiles from the front fly back at 70 % damage.

var deflected := 0


func _activate() -> bool:
	return true


func _start() -> void:
	deflected = 0
	player.abilities.primary.reset()
	player.effects.add("deflect", data.display_name, data.duration, {}, Color("b46bff"))
	player.visual.hold_pose("Deflect")
	player.sound("deflect_up", -2, 0.0, 38.0, "ability")
	Effects.instance.ring(player.global_position, Color(0.65, 0.25, 1.0), 2.4, 0.35)


## Called by projectiles about to hit the hero. True = it was turned around.
func try_deflect(p: Projectile) -> bool:
	if not active or player.flat_aim().dot(-Vector3(p.velocity.x, 0, p.velocity.z).normalized()) < 0.17:
		return false
	deflected += 1
	p.reflect(player, (player.aim_point() - p.global_position).normalized(), param("reflect", 0.7))
	player.rig.add_shake(0.25)
	player.sound("deflect_hit", 0, 0.08, 38.0, "ability")
	Effects.instance.burst(p.global_position, Color(0.75, 0.4, 1.0), 0.9)
	return true


func _finish() -> void:
	player.effects.remove("deflect")
	player.visual.hold_pose("")


func gauge() -> Dictionary:
	return {"label": "Deflect", "value": time_left / data.duration, "text": Localization.f("%d returned", deflected), "color": Color("b46bff")} if active else {}
