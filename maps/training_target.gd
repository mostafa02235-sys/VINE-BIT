class_name TrainingTarget
extends AnimatableBody3D
## Training robot. Stationary, or patrolling between two points; respawns after elimination.

signal target_eliminated(target: TrainingTarget)

const HEALTH := 105.0
const RESPAWN_TIME := 3.0

var health := HealthComponent.new()
var moving := false
var height_at: Callable
var _a := Vector3.ZERO
var _b := Vector3.ZERO
var _phase := 0.0
var _speed := 3.2
var _body: MeshInstance3D
var _bar: MeshInstance3D
var _shape := CollisionShape3D.new()
var _overlay: StandardMaterial3D
var _lean := Vector3.ZERO
var _lag := 1.0
var _show_bar := 0.0


func setup(a: Vector3, b := Vector3.INF, ground := Callable()) -> void:
	_a = a
	moving = b != Vector3.INF
	_b = b if moving else a
	height_at = ground
	position = a
	_phase = randf() * TAU


func _ready() -> void:
	collision_layer = 4
	collision_mask = 0
	sync_to_physics = false
	var c := CapsuleShape3D.new()
	c.radius = 0.42
	c.height = 1.9
	_shape.shape = c
	_shape.position.y = 1.1
	add_child(_shape)
	_body = MaterialLibrary.instance("target_bot")
	_body.visibility_range_end = 220.0
	add_child(_body)
	if not moving:
		_body.rotation.y = PI * 0.0
	_overlay = StandardMaterial3D.new()
	_overlay.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_overlay.albedo_color = Color(1, 1, 1, 0)
	var q := QuadMesh.new()
	q.size = Vector2(1.25, 0.13)
	var m := ShaderMaterial.new()
	m.shader = load("res://environments/shaders/health_bar.gdshader")
	m.render_priority = 5
	q.material = m
	_bar = MeshInstance3D.new()
	_bar.mesh = q
	_bar.position.y = 2.38
	_bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bar.visibility_range_end = 75.0
	_bar.extra_cull_margin = 3.0
	add_child(_bar)
	health.setup(HEALTH)
	add_child(health)
	health.died.connect(_on_died)


func _physics_process(delta: float) -> void:
	_phase += delta
	if moving and health.is_alive():
		var span := _a.distance_to(_b)
		var t := 0.5 - 0.5 * cos(_phase * _speed * 2.0 / span)
		var p := _a.lerp(_b, t)
		if height_at.is_valid():
			p.y = height_at.call(p.x, p.z)
		var v := p - position
		position = p
		_lean.z = lerpf(_lean.z, clampf(-v.x / delta * 0.045, -0.2, 0.2), 0.12)
	_lean.x = lerpf(_lean.x, 0.0, 0.14)
	if health.is_alive():
		_body.position.y = 0.06 + sin(_phase * 2.1) * 0.05
		_body.rotation = Vector3(_lean.x, _body.rotation.y, _lean.z)
		var cam := get_viewport().get_camera_3d()
		if cam:
			var to := cam.global_position - global_position
			_body.rotation.y = lerp_angle(_body.rotation.y, atan2(to.x, to.z), 0.05)
	_lag = move_toward(_lag, health.health / health.max_health, delta * 0.9)
	_bar.set_instance_shader_parameter("lag", _lag)


func hit(amount: float, at: Vector3, _dir: Vector3) -> float:
	var dealt := health.take_damage(amount, at)
	if dealt <= 0.0:
		return 0.0
	_bar.set_instance_shader_parameter("fill", health.health / health.max_health)
	Effects.instance.number(at + Vector3.UP * 0.35, dealt, not health.is_alive())
	_lean.x = -0.32
	if health.is_alive():
		_overlay.albedo_color = Color(1, 0.75, 0.6, 0.75)
		_body.material_overlay = _overlay
		var tw := create_tween()
		tw.tween_property(_overlay, "albedo_color:a", 0.0, 0.16)
		tw.tween_callback(func() -> void: _body.material_overlay = null)
	return dealt


func _on_died() -> void:
	_shape.set_deferred("disabled", true)
	_bar.visible = false
	Effects.instance.burst(global_position + Vector3.UP * 1.2, Color(1, 0.45, 0.1), 2.2)
	Effects.instance.burst(global_position + Vector3.UP * 0.6, Color(0.25, 1, 0.45), 1.3)
	Sfx.play_at("eliminate", global_position, 2, 0.03)
	target_eliminated.emit(self)
	var tw := create_tween().set_parallel()
	tw.tween_property(_body, "scale", Vector3(1.25, 0.02, 1.25), 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_property(_body, "rotation:y", _body.rotation.y + 5.0, 0.2)
	tw.chain().tween_callback(func() -> void: _body.visible = false)
	get_tree().create_timer(RESPAWN_TIME, false).timeout.connect(_respawn)


func _respawn() -> void:
	health.restore()
	_lag = 1.0
	_bar.set_instance_shader_parameter("fill", 1.0)
	_bar.visible = true
	_body.visible = true
	_body.material_overlay = null
	_body.scale = Vector3.ONE * 0.05
	_shape.set_deferred("disabled", false)
	var tw := create_tween()
	tw.tween_property(_body, "scale", Vector3.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Effects.instance.burst(global_position + Vector3.UP * 0.4, Color(0.2, 1, 0.45), 1.0)
