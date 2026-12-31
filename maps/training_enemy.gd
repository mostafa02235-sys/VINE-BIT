class_name TrainingEnemy
extends CharacterBody3D
## Simple combat robot: notices the hero, approaches, strikes or shoots, takes damage, respawns.
## Real AI comes in Phase 4.

signal enemy_eliminated(enemy: TrainingEnemy)

const NOTICE := 24.0
const RESPAWN_TIME := 5.0

var team := 1
var body_radius := 0.42
var display_name := "Training bot"
var ranged := false
var moving := true
var health := HealthComponent.new()
var target: Player
var respawns := true
var _home := Vector3.ZERO
var _body: MeshInstance3D
var _bar := HealthBar3D.new()
var _shape := CollisionShape3D.new()
var _reveal: MeshInstance3D
var _overlay := StandardMaterial3D.new()
var _tint: StandardMaterial3D
var _think := 0.0
var _cool := 1.0
var _wind := -1.0
var _sees := false
var _side := 1.0
var _knock := Vector3.ZERO
var _t := 0.0


func setup(at: Vector3, player: Player, shoots: bool) -> void:
	_home = at
	position = at
	target = player
	ranged = shoots
	display_name = "Blaster bot" if shoots else "Brawler bot"


func _ready() -> void:
	add_to_group("combatants")
	add_to_group("training_enemies")
	collision_layer = Combat.TARGET_LAYER
	collision_mask = Combat.WORLD | Combat.PLAYER_LAYER | Combat.TARGET_LAYER
	floor_snap_length = 0.4
	var c := CapsuleShape3D.new()
	c.radius = body_radius
	c.height = 1.9
	_shape.shape = c
	_shape.position.y = 1.0
	add_child(_shape)
	_body = MaterialLibrary.instance("target_bot")
	add_child(_body)
	_tint = StandardMaterial3D.new()
	_tint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_tint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_tint.albedo_color = Color(0.55, 0.12, 0.75, 0.42) if ranged else Color(0.9, 0.05, 0.03, 0.42)
	_body.material_overlay = _tint
	_overlay.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_overlay.albedo_color = Color(1, 0.75, 0.6, 0.6)
	_bar.position.y = 2.38
	add_child(_bar)
	health.setup(200.0)
	add_child(health)
	_bar.bind(health)
	health.died.connect(_on_died)
	_think = randf() * 0.2


func center() -> Vector3:
	return global_position + Vector3.UP * 1.2


func head_position() -> Vector3:
	return global_position + Vector3.UP * 1.84


func is_head(p: Vector3) -> bool:
	return p.y > global_position.y + 1.62


func set_revealed(on: bool) -> void:
	_reveal = Reveal.toggle(self, _body, _reveal, on)


func push(impulse: Vector3) -> void:
	_knock = Vector3(impulse.x, 0, impulse.z)
	velocity = impulse
	_wind = -1.0


func _physics_process(delta: float) -> void:
	if not health.is_alive():
		return
	_t += delta
	_cool = maxf(_cool - delta, 0.0)
	_think -= delta
	if _think <= 0.0: # expensive checks run five times a second, not every tick
		_think = 0.2
		_sees = target.health.is_alive() and global_position.distance_to(target.global_position) < NOTICE and Combat.line_of_sight(self, center(), target.center())
		if randf() < 0.12:
			_side = -_side
	var to := target.global_position - global_position
	to.y = 0.0
	var dist := to.length()
	var dir := to.normalized()
	var move := Vector3.ZERO
	if _wind >= 0.0:
		_wind -= delta
		if _wind < 0.0:
			_attack(dist, dir)
	elif _sees:
		if ranged:
			move = dir * (1.0 if dist > 13.0 else (-0.8 if dist < 7.0 else 0.0)) + dir.cross(Vector3.UP) * _side * 0.6
			if _cool <= 0.0:
				_begin(0.35)
		elif dist > 1.9:
			move = dir
		elif _cool <= 0.0:
			_begin(0.4)
	elif global_position.distance_to(_home) > 1.5:
		move = (_home - global_position).normalized() * 0.6
	if _knock.length() > 6.0:
		move = Vector3.ZERO # staggered: no walking while being thrown back
	_knock = _knock.move_toward(Vector3.ZERO, 24.0 * delta)
	var want := move * (3.4 if ranged else 4.3) + _knock
	velocity.x = move_toward(velocity.x, want.x, 40.0 * delta)
	velocity.z = move_toward(velocity.z, want.z, 40.0 * delta)
	velocity.y = velocity.y - 20.0 * delta if not is_on_floor() else maxf(velocity.y, -0.5)
	move_and_slide()
	if _sees or move.length() > 0.1:
		var face := dir if _sees else move
		_body.rotation.y = lerp_angle(_body.rotation.y, atan2(face.x, face.z), 0.16)
	var lunge := sin(clampf(1.0 - _wind / 0.4, 0, 1) * PI) if _wind >= 0.0 else 0.0
	_body.position.y = 0.05 + sin(_t * 5.0) * 0.03
	_body.rotation.x = lerpf(_body.rotation.x, clampf(Vector2(velocity.x, velocity.z).length() * 0.05, 0, 0.25) - lunge * 0.35, 0.25)
	if global_position.y < -20.0:
		global_position = _home


func _begin(wind: float) -> void:
	_wind = wind
	_cool = 1.9 if ranged else 1.3
	Sfx.play_at("enemy_charge", center(), -8)


func _attack(dist: float, dir: Vector3) -> void:
	if ranged:
		var from := center() + dir * 0.6 + Vector3.UP * 0.2
		var lead: Vector3 = target.center() + target.velocity * (from.distance_to(target.center()) / 26.0) * 0.6
		Effects.instance.projectile("enemy_bolt", self, team, from, (lead - from).normalized(), {"damage": 30.0, "speed": 26.0, "radius": 0.14}, center())
		Sfx.play_at("enemy_shot", from, -2, 0.08)
	else:
		_knock = dir * 5.0
		if dist < 2.7 and absf(target.global_position.y - global_position.y) < 1.8:
			Combat.hit(target, 40.0, self, target.center())


func on_hit(_dealt: float, _at: Vector3) -> void:
	_body.material_overlay = _overlay
	get_tree().create_timer(0.08, false).timeout.connect(func() -> void:
		if is_instance_valid(_body):
			_body.material_overlay = _tint)


func _on_died() -> void:
	_shape.set_deferred("disabled", true)
	_bar.visible = false
	_wind = -1.0
	velocity = Vector3.ZERO
	set_revealed(false)
	Effects.instance.burst(center(), Color(1, 0.25, 0.1), 2.4)
	Sfx.play_at("eliminate", global_position, 2, 0.05)
	enemy_eliminated.emit(self)
	var tw := create_tween()
	tw.tween_property(_body, "scale", Vector3(1.3, 0.02, 1.3), 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void: _body.visible = false)
	if respawns:
		get_tree().create_timer(RESPAWN_TIME, false).timeout.connect(respawn)


func respawn() -> void:
	if is_queued_for_deletion():
		return
	global_position = _home
	reset_physics_interpolation()
	health.restore()
	_knock = Vector3.ZERO
	_cool = 1.5
	_bar.visible = true
	_body.visible = true
	_body.scale = Vector3.ONE
	_shape.set_deferred("disabled", false)
	Effects.instance.burst(center(), Color(0.2, 1, 0.45), 1.0)
