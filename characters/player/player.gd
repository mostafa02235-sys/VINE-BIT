class_name Player
extends CharacterBody3D
## Locally controlled hero: movement, stance, combat hooks and life cycle.
## All intent comes from PlayerInput, so a network peer can drive the same class later.

signal eliminated
signal respawned

const ACCEL := 52.0
const DECEL := 62.0
const AIR_ACCEL := 15.0
const GRAVITY := 20.0
const MAX_STEP := 0.42
const STAND_HEIGHT := 1.8
const CROUCH_HEIGHT := 1.22

var hero: HeroData
var input := PlayerInput.new()
var health := HealthComponent.new()
var abilities := AbilitySystem.new()
var visual := HeroVisual.new()
var rig := CameraRig.new()
var orbs: FireOrbs
var crouching := false
var sprinting := false
var controls_enabled := true
var respawn_point := Transform3D.IDENTITY
var _shape := CapsuleShape3D.new()
var _collider := CollisionShape3D.new()
var _coyote := 0.0
var _jump_buffer := 0.0
var _airborne := 0.0
var _land_timer := 0.0
var _aim_timer := 0.0
var _stride := 0.0
var _jumped := false
var _fall_speed := 0.0


func setup(data: HeroData, at: Transform3D) -> void:
	hero = data
	respawn_point = at
	transform = Transform3D(Basis(), at.origin)
	rig.yaw = at.basis.get_euler().y
	collision_layer = 2
	collision_mask = 1 | 4
	floor_max_angle = deg_to_rad(48)
	floor_snap_length = 0.45
	floor_constant_speed = true
	_shape.radius = 0.36
	_shape.height = STAND_HEIGHT
	_collider.shape = _shape
	_collider.position.y = STAND_HEIGHT * 0.5
	add_child(_collider)
	health.setup(data.max_health)
	add_child(health)
	add_child(visual)
	visual.setup(data)
	visual.rotation.y = rig.yaw + PI
	add_child(rig)
	rig.setup(self)
	add_child(abilities)
	abilities.setup(data, self)
	orbs = abilities.primary as FireOrbs
	orbs.activated.connect(_on_attack)
	orbs.recharge_started.connect(func(_t: float) -> void:
		visual.fire("recharge"))
	orbs.recharge_finished.connect(func() -> void: visual.stop("recharge"))
	health.damaged.connect(_on_damaged)
	health.died.connect(_on_died)


func eye_height() -> float:
	if not health.is_alive():
		return 0.7
	return 1.08 if crouching else 1.64


func aim_point() -> Vector3:
	return rig.aim_point()


func muzzle_position() -> Vector3:
	if rig.first_person:
		return rig.camera.global_transform * Vector3(0.20, -0.14, -0.55)
	return global_position + rig.look_basis() * Vector3(0.26, 0, -0.62) + Vector3.UP * (eye_height() - 0.16)


func recharge_blend() -> float:
	return smoothstep(0.0, 0.25, orbs.recharge_left) * smoothstep(0.0, 0.25, orbs.recharge_time - orbs.recharge_left) if orbs.is_recharging() else 0.0


func _physics_process(delta: float) -> void:
	var alive := health.is_alive()
	var act := alive and controls_enabled
	if not act:
		input.clear()
	if input.take_view():
		rig.set_first_person(not rig.first_person)
	_update_stance(act, delta)
	_update_movement(act, delta)
	if act:
		if input.take_recharge():
			orbs.start_recharge()
		if input.fire:
			_aim_timer = 1.1
			orbs.hold()
		abilities.process_input(input)
	_update_visual(delta)
	if global_position.y < -25.0 and alive:
		health.take_damage(health.max_health, global_position)


func _update_stance(act: bool, delta: float) -> void:
	var want := act and input.crouch
	if crouching and not want and not _has_headroom():
		want = true
	crouching = want
	var h := move_toward(_shape.height, CROUCH_HEIGHT if crouching else STAND_HEIGHT, delta * 5.0)
	if not is_equal_approx(h, _shape.height):
		_shape.height = h
		_collider.position.y = h * 0.5


func _has_headroom() -> bool:
	return not test_move(global_transform, Vector3.UP * (STAND_HEIGHT - _shape.height + 0.05))


func _update_movement(act: bool, delta: float) -> void:
	var on_floor := is_on_floor()
	var wish := Vector3.ZERO
	if act:
		wish = Basis(Vector3.UP, rig.yaw) * Vector3(input.move.x, 0, input.move.y)
	var mag := minf(wish.length(), 1.0)
	sprinting = act and input.sprint and not crouching and input.move.y < -0.35 and mag > 0.5 and not input.fire
	var top := hero.crouch_speed if crouching else (hero.sprint_speed if sprinting else hero.walk_speed)
	var target := (wish.normalized() * top * mag) if mag > 0.05 else Vector3.ZERO
	var flat := Vector3(velocity.x, 0, velocity.z)
	var rate := (ACCEL if target.length() >= flat.length() - 0.1 else DECEL) if on_floor else AIR_ACCEL
	flat = flat.move_toward(target, rate * delta)
	velocity.x = flat.x
	velocity.z = flat.z

	_coyote = 0.11 if on_floor else maxf(_coyote - delta, 0.0)
	_jump_buffer = 0.13 if input.take_jump() else maxf(_jump_buffer - delta, 0.0)
	if on_floor:
		_jumped = false
	else:
		velocity.y = maxf(velocity.y - GRAVITY * (1.25 if velocity.y < 0.0 else 1.0) * delta, -45.0)
	if act and _jump_buffer > 0.0 and _coyote > 0.0:
		velocity.y = hero.jump_velocity
		_jump_buffer = 0.0
		_coyote = 0.0
		_jumped = true
		_airborne = 0.0
		Sfx.play_at("jump", global_position, -6)
	if on_floor and not _jumped and flat.length() > 0.2:
		_try_step_up(flat * delta)
	_fall_speed = minf(velocity.y, _fall_speed) if not on_floor else _fall_speed
	move_and_slide()

	if is_on_floor():
		if _airborne > 0.22:
			_land_timer = 0.26
			Sfx.play_at("land", global_position, -4 if _fall_speed < -9.0 else -10)
			if _fall_speed < -11.0:
				rig.add_shake(0.45)
		_airborne = 0.0
		_fall_speed = 0.0
		_stride += flat.length() * delta
		if _stride > (2.5 if sprinting else 1.9):
			_stride = 0.0
			Sfx.play_at("step_%d" % (randi() % 4), global_position, -18 if crouching else -9)
	else:
		_airborne += delta
	_land_timer = maxf(_land_timer - delta, 0.0)


## Climbs kerbs, slabs and single steps that a capsule would otherwise bump into.
func _try_step_up(motion: Vector3) -> void:
	var probe := motion + motion.normalized() * 0.08
	if not test_move(global_transform, probe):
		return
	var up := global_transform.translated(Vector3.UP * MAX_STEP)
	if test_move(global_transform, Vector3.UP * MAX_STEP) or test_move(up, probe):
		return
	var down := KinematicCollision3D.new()
	if not test_move(up.translated(probe), Vector3.DOWN * MAX_STEP, down):
		return
	var rise := MAX_STEP - down.get_travel().length()
	if rise > 0.02 and down.get_normal().angle_to(Vector3.UP) < floor_max_angle:
		global_position.y += rise + 0.005


func _update_visual(delta: float) -> void:
	_aim_timer = maxf(_aim_timer - delta, 0.0)
	visual.rotation.y = lerp_angle(visual.rotation.y, rig.yaw + PI, 1.0 - exp(-22.0 * delta))
	if not health.is_alive():
		visual.set_state("dead")
		visual.locomotion(Vector2.ZERO, false, 0.0, delta)
		return
	var local := Basis(Vector3.UP, rig.yaw).inverse() * Vector3(velocity.x, 0, velocity.z)
	visual.locomotion(Vector2(local.x, -local.z), _aim_timer > 0.0, rig.pitch, delta)
	if not is_on_floor() and (_jumped or _airborne > 0.16):
		visual.set_state("jump" if _jumped and velocity.y > -2.0 else "fall")
	elif crouching:
		visual.set_state("crouch")
	elif _land_timer > 0.0 and Vector2(velocity.x, velocity.z).length() < 2.0:
		visual.set_state("land")
	else:
		visual.set_state("ground")


func _on_attack() -> void:
	visual.fire("attack")
	rig.arms.attack()
	rig.add_shake(0.16)
	Settings.vibrate(14)


func _on_damaged(_amount: float, _from: Vector3) -> void:
	visual.fire("hit")
	visual.flash(Color(1, 0.12, 0.06, 0.55))
	rig.add_shake(0.6)
	Sfx.play("hurt", -3, 0.08)
	Settings.vibrate(45)


func _on_died() -> void:
	if rig.first_person:
		rig.set_first_person(false)
	Effects.instance.burst(global_position + Vector3.UP, Color(1, 0.2, 0.08), 1.6)
	Settings.vibrate(120)
	eliminated.emit()


func respawn() -> void:
	transform = Transform3D(Basis(), respawn_point.origin)
	reset_physics_interpolation()
	velocity = Vector3.ZERO
	rig.yaw = respawn_point.basis.get_euler().y
	rig.pitch = 0.0
	input.clear()
	input.crouch = false
	abilities.reset()
	health.restore()
	visual.set_state("ground")
	respawned.emit()
