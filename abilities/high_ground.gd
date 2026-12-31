class_name HighGround
extends Ability
## HAWK passive: +15 % damage while at least 5 m above the target.


func modify_outgoing(amount: float, target: Node3D) -> float:
	if player.global_position.y - target.global_position.y >= float(param("height", 5.0)):
		return amount * (1.0 + float(param("bonus", 0.15)))
	return amount
