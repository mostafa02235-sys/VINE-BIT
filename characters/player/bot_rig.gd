class_name BotRig
extends CameraRig
## View direction of a bot: yaw and pitch only. No camera, no arms, no shake.


func setup(p: Player) -> void:
	_player = p
	set_process(false)


func refit() -> void: pass
func land(_amount: float) -> void: pass
func ultimate_shot() -> void: pass
func add_shake(_amount: float) -> void: pass
func set_first_person(_on: bool) -> void: pass
func wall_push() -> float: return 0.0


func eye() -> Vector3:
	return _player.global_position + Vector3.UP * _player.eye_height()


func guide_to(point: Vector3, weight: float) -> void:
	var d := point - eye()
	if d.length() < 0.5:
		return
	yaw = lerp_angle(yaw, atan2(-d.x, -d.z), weight)
	pitch = clampf(lerpf(pitch, asin(clampf(d.normalized().y, -1, 1)), weight), PITCH_MIN, PITCH_MAX)


## Same meaning as the crosshair of a human player, measured from the eyes.
func aim_point() -> Vector3:
	var origin := eye()
	var fwd := -look_basis().z
	var q := PhysicsRayQueryParameters3D.create(origin + fwd * 0.4, origin + fwd * 220.0, _player.solid_mask(), [_player.get_rid()])
	var hit := _player.get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position if hit else origin + fwd * 220.0
