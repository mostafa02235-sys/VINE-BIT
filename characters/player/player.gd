class_name Player
extends CharacterBody3D
## Locally controlled hero: movement, stance, combat hooks and life cycle.
## All intent comes from PlayerInput, so a bot (AIController) or later a network peer drives the same
## class with the same rules. `local` is true only for the hero on this phone.
## `equip()` builds everything hero-specific and can be called again at any time (hero switching).

signal eliminated
signal respawned
signal hero_changed(hero: HeroData)
signal ability_used(ability: Ability)
signal dealt(amount: float, target: Node3D, is_elimination: bool, crit: bool)
signal screen_tint(color: Color, seconds: float)
signal notice(text: String)

const ACCEL := 52.0
const DECEL := 62.0
const AIR_ACCEL := 15.0
const GRAVITY := 20.0
const MAX_STEP := 0.42
const SLIDE_TIME := 0.75

## Training-only switches. The training map owns and sets them; every other mode leaves them off.
class Cheats:
	var infinite_ammo := false
	var no_cooldowns := false
	var instant_ultimate := false

var team := 0
var local := true ## false for bots: no camera, no vibration, sounds come from their position
var display_name := ""
var body_radius := 0.36
var hero: HeroData
var input := PlayerInput.new()
var cheats := Cheats.new()
var health := HealthComponent.new()
var effects := StatusEffects.new()
var ultimate := UltimateMeter.new()
var abilities: AbilitySystem
var visual: HeroVisual
var rig := CameraRig.new()
var crouching := false
var sprinting := false
var controls_enabled := true
var respawn_point := Transform3D.IDENTITY
var last_step := 0.0 ## metres really moved in the last physics tick
var _shape := CapsuleShape3D.new()
var _collider := CollisionShape3D.new()
var _stand_height := 1.8
var _coyote := 0.0
var _jump_buffer := 0.0
var _airborne := 0.0
var _land_timer := 0.0
var _aim_timer := 0.0
var _stride := 0.0
var _jumped := false
var _fall_speed := 0.0
var _forced := Vector3.ZERO
var _forced_left := 0.0
var sliding := 0.0 ## seconds left in a sprint slide
var _slide_dir := Vector3.ZERO
var _slide_wait := 0.0
var _heavy := false
var _wet := 0.0


func setup(data: HeroData, at: Transform3D) -> void:
	respawn_point = at
	transform = Transform3D(Basis(), at.origin)
	rig.yaw = at.basis.get_euler().y
	add_to_group("combatants")
	collision_layer = Combat.body_layer(team)
	collision_mask = solid_mask()
	floor_max_angle = deg_to_rad(48)
	floor_snap_length = 0.45
	floor_constant_speed = true
	_collider.shape = _shape
	add_child(_collider)
	for n: Node in [health, effects, ultimate]:
		add_child(n)
	health.filters = [_filter_incoming]
	health.damaged.connect(_on_damaged)
	health.died.connect(_on_died)
	add_child(rig)
	equip(data)


## Switches to a hero: ends every running effect of the old one, then rebuilds body and abilities.
func equip(data: HeroData) -> void:
	if abilities:
		_clear_combat_state()
		abilities.queue_free()
		remove_child(abilities)
		visual.queue_free()
		remove_child(visual)
	hero = data
	body_radius = data.hit_radius
	_stand_height = data.hit_height
	_shape.radius = data.hit_radius
	_shape.height = _stand_height
	_collider.position.y = _stand_height * 0.5
	health.setup(data.max_health)
	ultimate.setup(data)
	visual = HeroVisual.new()
	add_child(visual)
	visual.setup(data)
	visual.rotation.y = rig.yaw + PI
	visual.in_play = true
	abilities = AbilitySystem.new()
	add_child(abilities)
	abilities.setup(data, self)
	if rig.camera == null:
		rig.setup(self)
	else:
		rig.refit()
	hero_changed.emit(data)


## Called on death, respawn, hero switch and when leaving the map: nothing temporary survives.
func _clear_combat_state() -> void:
	abilities.reset()
	effects.clear()
	stop_forced_motion()
	velocity = Vector3.ZERO
	sliding = 0.0
	input.clear()
	screen_tint.emit(Color.BLACK, 0.0)


func _exit_tree() -> void:
	if abilities and Effects.instance:
		abilities.cancel_all()


func solid_mask() -> int:
	return Combat.WORLD | Combat.body_mask(team)


# ------------------------------------------------------------------ queries used by abilities
## Sound of this hero: in the ear for the local player, at the body for everyone else.
## `loud` is how far bots can hear it, in metres.
func sound(n: String, db := 0.0, pitch_var := 0.0, loud := 38.0, kind := "ability") -> void:
	if local:
		Sfx.play(n, db, pitch_var)
	else:
		Sfx.play_at(n, center(), db + 2.0, maxf(pitch_var, 0.03))
	if loud > 0.0:
		NoiseBus.report(self, global_position, kind, loud)


func vibrate(ms: int) -> void:
	if local:
		Settings.vibrate(ms)


func eye_height() -> float:
	var s := hero.model_scale
	if not health.is_alive():
		return 0.7
	return (1.08 if crouching else 1.64) * s


func center() -> Vector3:
	return global_position + Vector3.UP * _shape.height * 0.55


func head_position() -> Vector3:
	return global_position + Vector3.UP * eye_height()


func is_head(p: Vector3) -> bool:
	return p.y > global_position.y + eye_height() - 0.17


func aim_point() -> Vector3:
	return rig.aim_point()


func flat_aim() -> Vector3:
	return Basis(Vector3.UP, rig.yaw) * Vector3.FORWARD


func wish_direction() -> Vector3:
	return (Basis(Vector3.UP, rig.yaw) * Vector3(input.move.x, 0, input.move.y)).normalized()


func muzzle_position() -> Vector3:
	if rig.first_person:
		return rig.camera.global_transform * Vector3(0.20 if hero.weapon != "bow" else 0.02, -0.12, -0.6)
	return global_position + rig.look_basis() * Vector3(0.26 if hero.weapon != "bow" else 0.05, 0, -0.72) + Vector3.UP * (eye_height() - 0.16)


## Bow draw and PERFECT AIM narrow the view a little.
func aim_zoom() -> float:
	return clampf(visual.bow_draw, 0, 1) * 0.8 if hero.weapon == "bow" else (0.25 if input.fire and hero.weapon != "blades" else 0.0)


func recharge_blend() -> float:
	var m := abilities.primary as MagazineWeapon
	if m == null or not m.is_recharging():
		return 0.0
	return smoothstep(0.0, 0.25, m.recharge_left) * smoothstep(0.0, 0.25, m.recharge_time - m.recharge_left)


func passive_attack_speed() -> float:
	return abilities.passive.attack_speed() if abilities.passive.has_method("attack_speed") else 1.0


## Fires a pooled projectile from the hands to whatever is under the crosshair.
func launch(kind: String, cfg: Dictionary) -> Projectile:
	var origin := muzzle_position()
	var goal := aim_point()
	var dir := (goal - origin).normalized()
	# very close targets sit behind the hands: shoot along the view instead
	if dir.dot(-rig.look_basis().z) < 0.6:
		dir = -rig.look_basis().z
	_aim_timer = 1.1
	return Effects.instance.projectile(kind, self, team, origin, dir, cfg, global_position + Vector3.UP * eye_height() * 0.85)


# ------------------------------------------------------------------ damage pipeline hooks
func outgoing_damage(amount: float, target: Node3D) -> float:
	for a in abilities.all():
		amount = a.modify_outgoing(amount, target)
	return amount * effects.factor("damage_dealt")


func _filter_incoming(amount: float, _from: Vector3) -> float:
	if abilities.passive.has_method("modify_incoming"):
		amount = abilities.passive.modify_incoming(amount)
	return amount * effects.factor("damage_taken")


func on_dealt(amount: float, target: Node3D, is_elimination: bool, crit: bool) -> void:
	if local:
		GameState.add_stat("hits")
		GameState.add_stat("damage", int(amount))
	ultimate.add_damage(amount)
	if is_elimination:
		ultimate.add_elimination()
	for a in abilities.all():
		a.on_dealt(amount, target, is_elimination)
	dealt.emit(amount, target, is_elimination, crit)


func try_deflect(p: Projectile) -> bool:
	for a in abilities.slots:
		if a is Deflect and a.try_deflect(p):
			return true
	return false


## One trigger pull (orb, bolt, arrow or swing), counted for accuracy.
func on_shot() -> void:
	if local:
		GameState.add_stat("shots")
	if Combat.recorder:
		Combat.recorder.on_shot(self)


func push(impulse: Vector3) -> void:
	velocity += impulse


func set_revealed(on: bool) -> void:
	visual.set_revealed(on)


# ------------------------------------------------------------------ forced movement (dash, grapple, rush)
## Moves with a fixed velocity through the normal collision solver, so walls always stop it.
func force_motion(v: Vector3, seconds: float, through_enemies: bool) -> void:
	_forced = v
	_forced_left = seconds
	collision_mask = Combat.WORLD if through_enemies else solid_mask()


## A dash, rush or grapple is moving the hero right now.
func active_motion() -> bool:
	return _forced_left > 0.0


func stop_forced_motion() -> void:
	if _forced_left > 0.0 or _forced != Vector3.ZERO:
		velocity = velocity.limit_length(hero.sprint_speed)
	_forced = Vector3.ZERO
	_forced_left = 0.0
	collision_mask = solid_mask()


func _physics_process(delta: float) -> void:
	var alive := health.is_alive()
	var act := alive and controls_enabled
	if not act:
		input.clear()
	if input.take_view():
		rig.set_first_person(not rig.first_person)
	_update_stance(act, delta)
	var before := global_position
	if _forced_left > 0.0 and alive:
		_forced_left -= delta
		velocity = _forced
		move_and_slide()
		_airborne = 0.2 if not is_on_floor() else 0.0
		if _forced_left <= 0.0:
			stop_forced_motion()
	else:
		_update_movement(act, delta)
	last_step = global_position.distance_to(before)
	if act:
		if cheats.instant_ultimate and not ultimate.frozen:
			ultimate.add(100.0)
		var primary := abilities.primary
		if input.take_recharge() and primary is MagazineWeapon:
			primary.start_recharge()
		if input.fire:
			_aim_timer = 1.1
			primary.hold(delta)
		else:
			primary.release()
		abilities.process_input(input)
	_update_visual(delta)
	if global_position.y < -25.0 and alive:
		health.invulnerable = false
		health.infinite = false
		health.take_damage(1e6, global_position)


func _update_stance(act: bool, delta: float) -> void:
	var want := (act and input.crouch) or sliding > 0.0
	if crouching and not want and not _has_headroom():
		want = true
	crouching = want
	var h := move_toward(_shape.height, _stand_height * 0.68 if crouching else _stand_height, delta * 5.0)
	if not is_equal_approx(h, _shape.height):
		_shape.height = h
		_collider.position.y = h * 0.5


func _has_headroom() -> bool:
	return not test_move(global_transform, Vector3.UP * (_stand_height - _shape.height + 0.05))


func _update_movement(act: bool, delta: float) -> void:
	var on_floor := is_on_floor()
	var wish := Vector3.ZERO
	if act:
		wish = Basis(Vector3.UP, rig.yaw) * Vector3(input.move.x, 0, input.move.y)
	var mag := minf(wish.length(), 1.0)
	sprinting = act and input.sprint and not crouching and input.move.y < -0.35 and mag > 0.5 and not input.fire
	_slide_wait = maxf(_slide_wait - delta, 0.0)
	if act and on_floor and sliding <= 0.0 and _slide_wait <= 0.0 and input.crouch and Vector2(velocity.x, velocity.z).length() > hero.walk_speed * 1.12:
		_start_slide()
	var top := (hero.crouch_speed if crouching else (hero.sprint_speed if sprinting else hero.walk_speed)) * effects.factor("speed")
	var target := (wish.normalized() * top * mag) if mag > 0.05 else Vector3.ZERO
	var flat := Vector3(velocity.x, 0, velocity.z)
	var rate := (ACCEL if target.length() >= flat.length() - 0.1 else DECEL) if on_floor else AIR_ACCEL
	flat = flat.move_toward(target, rate * delta)
	if sliding > 0.0:
		sliding -= delta
		var k := clampf(sliding / SLIDE_TIME, 0, 1)
		flat = _slide_dir * lerpf(hero.crouch_speed, hero.sprint_speed * 1.18, k * k * (3.0 - 2.0 * k)) * effects.factor("speed")
		if not on_floor or not act or is_on_wall():
			sliding = 0.0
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
		sliding = 0.0
		Sfx.play_at("jump", global_position, -6)
		NoiseBus.report(self, global_position, "step", 12.0)
	if on_floor and not _jumped and flat.length() > 0.2:
		_try_step_up(flat * delta)
	_fall_speed = minf(velocity.y, _fall_speed) if not on_floor else _fall_speed
	move_and_slide()

	if is_on_floor():
		if _airborne > 0.22:
			_heavy = _fall_speed < -11.5
			_land_timer = 0.55 if _heavy else 0.26
			rig.land(clampf(-_fall_speed / 16.0, 0.15, 1.0))
			if _fall_speed < -7.0:
				Effects.instance.dust(global_position, clampf(-_fall_speed / 12.0, 0.6, 1.6), ground_surface())
			Sfx.play_at("land", global_position, -4 if _fall_speed < -9.0 else -10)
			NoiseBus.report(self, global_position, "step", 16.0 if _fall_speed < -7.0 else 9.0)
			if _fall_speed < -11.0:
				rig.add_shake(0.45)
		_airborne = 0.0
		_fall_speed = 0.0
		_stride += flat.length() * delta
		if _stride > (2.5 if sprinting else 1.9):
			_stride = 0.0
			Sfx.play_at("step_%d" % (randi() % 4), global_position, -18 if crouching else -9)
			NoiseBus.report(self, global_position, "step", 2.5 if crouching else (18.0 if sprinting else 11.0))
			if sprinting:
				Effects.instance.dust(global_position, 0.45, ground_surface())
	else:
		_airborne += delta
	_land_timer = maxf(_land_timer - delta, 0.0)


## Crouching at sprint speed becomes a short slide in the running direction.
func _start_slide() -> void:
	sliding = SLIDE_TIME
	_slide_wait = 1.1
	_slide_dir = Vector3(velocity.x, 0, velocity.z).normalized()
	Sfx.play_at("dash", global_position, -14)
	Effects.instance.dust(global_position, 1.0, ground_surface())


## What the hero stands on: decides step dust, splashes and impact style.
func ground_surface() -> String:
	return Effects.instance.surface_at(global_position + Vector3.UP * 0.3, Vector3.DOWN, 0.9)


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
	elif sliding > 0.0:
		visual.set_state("slide")
	elif crouching:
		visual.set_state("crouch")
	elif _land_timer > 0.0 and Vector2(velocity.x, velocity.z).length() < 2.0:
		visual.set_state("heavy" if _heavy else "land")
	else:
		visual.set_state("ground")


func _on_damaged(amount: float, _from: Vector3) -> void:
	for a in abilities.all():
		a.on_damaged(amount)
	visual.fire("hit")
	visual.flash(Color(1, 0.12, 0.06, 0.55))
	rig.add_shake(0.6)
	if local:
		Sfx.play("hurt", -3, 0.08)
		Settings.vibrate(45)


func _on_died() -> void:
	_clear_combat_state()
	if rig.first_person:
		rig.set_first_person(false)
	Effects.instance.burst(global_position + Vector3.UP, hero.accent, 1.6)
	Effects.instance.motes(global_position + Vector3.UP * 0.9, hero.accent, 1.2)
	visual.dissolve(1.0, 1.1, 0.7)
	collision_layer = 0 # a beaten hero blocks nobody's shot
	vibrate(120)
	eliminated.emit()


func respawn() -> void:
	_clear_combat_state()
	transform = Transform3D(Basis(), respawn_point.origin)
	reset_physics_interpolation()
	rig.yaw = respawn_point.basis.get_euler().y
	rig.pitch = 0.0
	input.crouch = false
	health.restore()
	collision_layer = Combat.body_layer(team)
	visual.set_state("ground")
	visual.dissolve(0.0, 0.8)
	Effects.instance.ring(global_position + Vector3.UP * 0.05, hero.accent, 2.4, 0.6)
	Effects.instance.motes(global_position + Vector3.UP * 0.9, hero.accent, 1.0)
	respawned.emit()
