class_name HeroPoseModifier
extends SkeletonModifier3D
## Runs after the animation tree and layers everything procedural on the skeleton:
## body proportions, eight-direction strafing, turning in place, leaning into speed changes,
## aim pitch, recoil, head tracking, and feet that follow the ground.

var lower_yaw := 0.0
var aim_pitch := 0.0
var lean := Vector2.ZERO ## x = roll into turns, y = pitch with acceleration (radians)
var look := Vector2.ZERO ## head yaw / pitch (radians)
var recoil := 0.0
var sway := 0.0 ## extra hip roll for heavy heroes
var proportions := {} ## bone -> uniform scale
var foot_weight := 0.0
var foot_offset := {"l": 0.0, "r": 0.0} ## ground height under each foot, relative to the hero's origin
var foot_normal := {"l": Vector3.UP, "r": Vector3.UP} ## in skeleton space
var feet_world := {"l": Vector3.ZERO, "r": Vector3.ZERO} ## read by HeroVisual to place its ground rays
var _pelvis := -1
var _spine: Array[int] = []
var _neck := -1
var _head := -1
var _legs := {}
var _scales: Array = []


func setup(sk: Skeleton3D, scales: Dictionary) -> void:
	_pelvis = sk.find_bone("pelvis")
	for b in ["spine_01", "spine_02", "spine_03"]:
		_spine.append(sk.find_bone(b))
	_neck = sk.find_bone("neck_01")
	_head = sk.find_bone("Head")
	for s in ["l", "r"]:
		_legs[s] = [sk.find_bone("thigh_" + s), sk.find_bone("calf_" + s), sk.find_bone("foot_" + s)]
	proportions = scales
	for b: String in scales:
		if sk.find_bone(b) >= 0:
			_scales.append([sk.find_bone(b), Vector3.ONE * float(scales[b])])


func _process_modification_with_delta(_delta: float) -> void:
	var sk := get_skeleton()
	if sk == null or _pelvis < 0:
		return
	for s: Array in _scales:
		sk.set_bone_pose_scale(s[0], s[1])
	if absf(lower_yaw) > 0.001:
		_rotate(sk, _pelvis, Basis(Vector3.UP, lower_yaw))
		for b in _spine:
			_rotate(sk, b, Basis(Vector3.UP, -lower_yaw / 3.0))
	if lean.length_squared() > 0.00001 or absf(sway) > 0.0005:
		_rotate(sk, _pelvis, Basis(Vector3.BACK, lean.x * 0.55 + sway) * Basis(Vector3.RIGHT, lean.y * 0.6))
		_rotate(sk, _spine[1], Basis(Vector3.BACK, lean.x * 0.45 - sway * 1.3) * Basis(Vector3.RIGHT, lean.y * 0.4))
	var pitch := -aim_pitch - recoil
	if absf(pitch) > 0.001:
		for b in _spine:
			_rotate(sk, b, Basis(Vector3.RIGHT, pitch / 3.0))
	if look.length_squared() > 0.00001:
		_rotate(sk, _neck, Basis(Vector3.UP, look.x * 0.4) * Basis(Vector3.RIGHT, -look.y * 0.35))
		_rotate(sk, _head, Basis(Vector3.UP, look.x * 0.6) * Basis(Vector3.RIGHT, -look.y * 0.65))
	_plant_feet(sk)


## Two-bone IK for both legs. The pelvis drops far enough for the lower foot to reach the ground.
func _plant_feet(sk: Skeleton3D) -> void:
	var feet := {}
	for s: String in _legs:
		feet[s] = sk.get_bone_global_pose(_legs[s][2])
		feet_world[s] = sk.global_transform * (feet[s] as Transform3D).origin
	if foot_weight < 0.01:
		return
	var k: float = 1.0 / sk.global_basis.get_scale().y
	var ol: float = foot_offset.l * foot_weight * k
	var or_: float = foot_offset.r * foot_weight * k
	var drop := minf(minf(ol, or_), 0.0)
	if absf(drop) < 0.002 and absf(ol) < 0.002 and absf(or_) < 0.002:
		return
	var p := sk.get_bone_global_pose(_pelvis)
	p.origin.y += drop
	sk.set_bone_global_pose(_pelvis, p)
	_leg(sk, _legs.l, feet.l, ol, foot_normal.l)
	_leg(sk, _legs.r, feet.r, or_, foot_normal.r)


func _leg(sk: Skeleton3D, bones: Array, foot: Transform3D, lift: float, normal: Vector3) -> void:
	var a := sk.get_bone_global_pose(bones[0])
	var b := sk.get_bone_global_pose(bones[1])
	var c := sk.get_bone_global_pose(bones[2])
	var target := foot.origin + Vector3.UP * lift
	var l1 := a.origin.distance_to(b.origin)
	var l2 := b.origin.distance_to(c.origin)
	var d := target - a.origin
	var len := clampf(d.length(), 0.1, (l1 + l2) * 0.998)
	d = d.normalized()
	# keep the knee on the side where the animation has it
	var pole := b.origin - a.origin
	pole = (pole - d * pole.dot(d))
	if pole.length() < 0.001:
		pole = Vector3.BACK
	pole = pole.normalized()
	var x := (l1 * l1 - l2 * l2 + len * len) / (2.0 * len)
	var knee := a.origin + d * x + pole * sqrt(maxf(l1 * l1 - x * x, 0.0))
	_aim(sk, bones[0], a, b.origin - a.origin, knee - a.origin)
	b = sk.get_bone_global_pose(bones[1])
	c = sk.get_bone_global_pose(bones[2])
	_aim(sk, bones[1], b, c.origin - b.origin, a.origin + d * len - b.origin)
	# sole follows the slope
	var tilt := Quaternion(Vector3.UP, normal.normalized())
	c = sk.get_bone_global_pose(bones[2])
	c.basis = Basis(Quaternion.IDENTITY.slerp(tilt, foot_weight)) * foot.basis
	sk.set_bone_global_pose(bones[2], c)


func _aim(sk: Skeleton3D, bone: int, pose: Transform3D, from: Vector3, to: Vector3) -> void:
	if from.length() < 0.001 or to.length() < 0.001:
		return
	pose.basis = Basis(Quaternion(from.normalized(), to.normalized())) * pose.basis
	sk.set_bone_global_pose(bone, pose)


func _rotate(sk: Skeleton3D, bone: int, by: Basis) -> void:
	var p := sk.get_bone_global_pose(bone)
	p.basis = by * p.basis
	sk.set_bone_global_pose(bone, p)
