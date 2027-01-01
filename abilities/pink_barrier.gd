class_name PinkBarrier
extends Ability
## Transparent wall, 400 HP for 6 s. Stops enemy projectiles; NOVA's own shots pass.

var barrier: EnergyBarrier


func _activate() -> bool:
	return true


func _start() -> void:
	var fwd := player.flat_aim()
	barrier = EnergyBarrier.new()
	barrier.setup(player.team, param("health", 400.0))
	barrier.owner_hero = player
	Effects.instance.add_child(barrier)
	barrier.global_transform = Transform3D(Basis.looking_at(fwd, Vector3.UP), player.global_position + fwd * 2.4)
	barrier.health.died.connect(cancel)
	player.visual.fire("ability", "Deploy", 1.5)
	player.sound("barrier", -2, 0.0, 38.0, "ability")


func _finish() -> void:
	if is_instance_valid(barrier):
		barrier.close()
	barrier = null


func gauge() -> Dictionary:
	if not active or not is_instance_valid(barrier):
		return {}
	return {"label": "Barrier", "value": barrier.health.ratio(), "text": str(ceili(barrier.health.health)), "color": Color("ff7fb8")}


func _exit_tree() -> void:
	_finish()
