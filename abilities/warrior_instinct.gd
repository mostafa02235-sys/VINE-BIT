class_name WarriorInstinct
extends Ability
## RAVEN passive: 20 % damage resistance below 30 % health.


func engaged() -> bool:
	return player.health.is_alive() and player.health.ratio() < float(param("threshold", 0.3))


func modify_incoming(amount: float) -> float:
	return amount * (1.0 - float(param("resistance", 0.2))) if engaged() else amount


func gauge() -> Dictionary:
	return {"label": "Instinct", "value": 1.0, "text": "-20% damage", "color": Color("ff5a4a")} if engaged() else {}
