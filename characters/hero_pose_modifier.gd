class_name HeroPoseModifier
extends SkeletonModifier3D
## Runs after animation: turns the hips towards the movement direction (strafing) while the
## torso keeps facing the aim, and bends the spine to follow the camera pitch.

var lower_yaw := 0.0
var aim_pitch := 0.0
var _pelvis := -1
var _spine: Array[int] = []


func _ready() -> void:
	var sk := get_skeleton()
	_pelvis = sk.find_bone("pelvis")
	for b in ["spine_01", "spine_02", "spine_03"]:
		_spine.append(sk.find_bone(b))


func _process_modification_with_delta(_delta: float) -> void:
	var sk := get_skeleton()
	if sk == null or _pelvis < 0:
		return
	if absf(lower_yaw) > 0.001:
		_rotate(sk, _pelvis, Basis(Vector3.UP, lower_yaw))
		for b in _spine:
			_rotate(sk, b, Basis(Vector3.UP, -lower_yaw / 3.0))
	if absf(aim_pitch) > 0.001:
		for b in _spine:
			_rotate(sk, b, Basis(Vector3.RIGHT, -aim_pitch / 3.0))


func _rotate(sk: Skeleton3D, bone: int, by: Basis) -> void:
	var p := sk.get_bone_global_pose(bone)
	p.basis = by * p.basis
	sk.set_bone_global_pose(bone, p)
