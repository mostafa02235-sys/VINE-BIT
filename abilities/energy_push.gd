class_name EnergyPush
extends Ability
## Circular wave: 70 damage and a strong shove to everything within 8 m that is not behind a wall.


func _activate() -> bool:
	var radius: float = param("radius", 8.0)
	var c := player.center()
	for e in Combat.victims(player):
		if e.center().distance_to(c) > radius or not Combat.line_of_sight(player, c, e.center()):
			continue
		var away: Vector3 = e.center() - c
		away.y = 0.0
		Combat.hit(e, param("damage", 70.0), player, e.center())
		if e.has_method("push"):
			e.push(away.normalized() * float(param("force", 14.0)) + Vector3.UP * 4.0)
	player.visual.fire("ability", "Push", 1.5)
	player.rig.add_shake(0.5)
	player.sound("push", 0, 0.0, 38.0, "ability")
	Effects.instance.ring(player.global_position, Color(1.0, 0.3, 0.65), radius, 0.45)
	Effects.instance.dome(player.center(), Color(1.0, 0.3, 0.65), radius, 0.4)
	return true
