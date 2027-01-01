class_name CameraRig
extends Node3D
## Third-person shoulder camera and first-person camera with instant switching.

signal view_changed(first_person: bool)

const MASK := 1
const PITCH_MIN := deg_to_rad(-72)
const PITCH_MAX := deg_to_rad(76)

var yaw := 0.0
var pitch := 0.0
var first_person := false
var camera: Camera3D
var arms: FirstPersonArms
var last_look := Vector2.ZERO
var _player: Player
var _dist := 3.0
var _eye := 1.62
var _shake := 0.0
var _base_fov := 70.0
var _fov := 70.0
var _dip := 0.0
var _dip_vel := 0.0
var _cine := 0.0
var _side := 1.0
var _zoom := 0.0 ## 0..1 aim zoom
var _fade := false
var _shape := SphereShape3D.new()
var _query := PhysicsShapeQueryParameters3D.new()


func setup(p: Player) -> void:
	_player = p
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	camera = Camera3D.new()
	camera.near = 0.06
	camera.far = 520.0
	add_child(camera)
	camera.make_current()
	arms = FirstPersonArms.new()
	camera.add_child(arms)
	refit()
	_shape.radius = 0.2
	_query.shape = _shape
	_query.collision_mask = MASK
	_apply_fov()
	Settings.changed.connect(func(k: String) -> void:
		if k in ["fov", "fp_fov"]:
			_apply_fov())


## Rebuilds the hero-specific part (view model) after a hero switch.
func refit() -> void:
	arms.setup(_player.hero, _player.visual)
	arms.show_view(first_person)
	_player.visual.set_shadow_only(first_person)
	_eye = _player.eye_height()


## Turns the view towards a world point by `weight` (0..1). Used by PERFECT AIM only.
func guide_to(point: Vector3, weight: float) -> void:
	var d := point - camera.global_position
	if d.length() < 0.5:
		return
	yaw = lerp_angle(yaw, atan2(-d.x, -d.z), weight)
	pitch = clampf(lerpf(pitch, asin(clampf(d.normalized().y, -1, 1)), weight), PITCH_MIN, PITCH_MAX)


## The setting is horizontal-feeling FOV at 16:9; first person gets slightly more.
func _apply_fov() -> void:
	_base_fov = float(Settings.get_value("fp_fov")) if first_person else float(Settings.get_value("fov")) * 0.92


## Landing dip, scaled by impact.
func land(amount: float) -> void:
	_dip_vel -= amount * 1.9


## Short orbit when an ultimate starts. Control and aim stay untouched.
func ultimate_shot() -> void:
	if Settings.get_value("cinematic_ultimate") and not first_person:
		_cine = 1.0


func _spring(delta: float) -> void:
	_dip_vel += (-_dip * 190.0 - _dip_vel * 17.0) * minf(delta, 0.03)
	_dip += _dip_vel * minf(delta, 0.03)


func set_first_person(on: bool) -> void:
	first_person = on
	arms.show_view(on)
	_player.visual.set_shadow_only(on)
	_apply_fov()
	view_changed.emit(on)


func add_shake(amount: float) -> void:
	if Settings.get_value("camera_shake"):
		_shake = minf(_shake + amount, 1.0)


func look_basis() -> Basis:
	return Basis.from_euler(Vector3(pitch, yaw, 0))


func _process(delta: float) -> void:
	if _player == null:
		return
	last_look = _player.input.take_look()
	yaw = wrapf(yaw - last_look.x, -PI, PI)
	pitch = clampf(pitch - last_look.y, PITCH_MIN, PITCH_MAX)
	_eye = lerpf(_eye, _player.eye_height(), 1.0 - exp(-14.0 * delta))
	_spring(delta)
	var motion: float = Settings.get_value("camera_motion")
	_cine = maxf(_cine - delta / 1.1, 0.0)
	_side = lerpf(_side, -1.0 if Settings.get_value("left_shoulder") else 1.0, 1.0 - exp(-10.0 * delta))
	_zoom = lerpf(_zoom, _player.aim_zoom(), 1.0 - exp(-10.0 * delta))
	var speed := Vector2(_player.velocity.x, _player.velocity.z).length()
	var rush := clampf((speed - _player.hero.walk_speed) / 4.0, 0.0, 1.5) * 6.0 * motion
	_fov = lerpf(_fov, _base_fov + rush - _zoom * 13.0, 1.0 - exp(-8.0 * delta))
	camera.fov = _fov
	var base := _player.get_global_transform_interpolated().origin
	var b := look_basis()
	var pos: Vector3
	if first_person:
		pos = base + Vector3.UP * (_eye + _dip * 0.5 * motion) + Basis(Vector3.UP, yaw) * Vector3(0, 0, -0.10)
	else:
		var pivot := base + Vector3.UP * (_eye - 0.12 + _dip * 0.35 * motion)
		var side := _sweep(pivot, b.x * (0.58 + 0.08 * _zoom) * _side + Vector3.UP * 0.10)
		var want := lerpf(3.45, 2.2, clampf(pitch / PITCH_MAX, 0, 1)) * float(Settings.get_value("camera_distance")) * (1.0 - 0.26 * _zoom)
		if _cine > 0.0:
			want += sin(_cine * PI) * 1.5
		var shoulder := pivot + side
		var back := _sweep(shoulder, b.z * want).length()
		# snap in at once so the lens never enters a wall, ease back out
		_dist = back if back < _dist else lerpf(_dist, back, 1.0 - exp(-7.0 * delta))
		pos = shoulder + b.z * _dist
		_player.visual.visible = _dist > 0.85
		_set_fade(_dist < 1.55)
	if _shake > 0.0:
		_shake = maxf(_shake - delta * 2.6, 0.0)
		var s := _shake * _shake * 0.03
		b = b * Basis.from_euler(Vector3(randf_range(-s, s), randf_range(-s, s), 0))
	if _cine > 0.0:
		# swings round the hero and back; the crosshair ray keeps using look_basis()
		var a := sin(_cine * PI) * 0.42 * _side
		var pv := base + Vector3.UP * _eye
		pos = pv + Basis(Vector3.UP, a) * (pos - pv)
		b = Basis(Vector3.UP, a) * b
	camera.global_transform = Transform3D(b, pos)
	if first_person:
		_player.visual.visible = true
		var v := _player.velocity
		arms.update(delta, last_look, Vector2(v.x, v.z).length(), _player.is_on_floor(), _player.recharge_blend(), _player.sprinting, wall_push())


## Moves a small sphere and returns the part of `motion` that is free of walls.
func _sweep(from: Vector3, motion: Vector3) -> Vector3:
	_query.transform = Transform3D(Basis(), from)
	_query.motion = motion
	var r := get_world_3d().direct_space_state.cast_motion(_query)
	return motion * r[0] if r.size() > 0 else motion


## Where the hero looks from. Lets an AIController take over a hero that a person was playing.
func eye() -> Vector3:
	return _player.global_position + Vector3.UP * _player.eye_height()


## World point under the crosshair.
func aim_point() -> Vector3:
	var origin := camera.global_position
	var fwd := -look_basis().z
	var start := origin + fwd * (0.1 if first_person else _dist + 0.35)
	var q := PhysicsRayQueryParameters3D.create(start, origin + fwd * 220.0, 1 | 4)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position if hit else origin + fwd * 220.0


## Makes the hero see-through when a wall pushes the lens so close that the body would hide the target.
func _set_fade(on: bool) -> void:
	if on != _fade:
		_fade = on
		_player.visual.set_see_through(on)


## 0..1: how far the first-person weapon has to be pulled back because a wall is right ahead.
func wall_push() -> float:
	var q := PhysicsRayQueryParameters3D.create(camera.global_position, camera.global_position - look_basis().z * 1.05, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return clampf(1.0 - (camera.global_position.distance_to(hit.position) - 0.25) / 0.8, 0, 1) if hit else 0.0
