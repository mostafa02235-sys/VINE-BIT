class_name TrainingTarget
extends AnimatableBody3D
## Training robot. Stationary or patrolling; optional shield, head-only or endless DPS variant.

signal target_eliminated(target: TrainingTarget)

const HEALTH := 105.0
const RESPAWN_TIME := 3.0
const SIZE := 1.0

var team := 1
var body_radius := 0.42
var display_name := "Target"
var health := HealthComponent.new()
var moving := false
var head_only := false
var height_at: Callable
var hp := HEALTH
var shield := 0.0
var endless := false
var respawn_enabled := true
var _a := Vector3.ZERO
var _b := Vector3.ZERO
var _phase := 0.0
var _speed := 3.2
var _body: MeshInstance3D
var _bar: HealthBar3D
var _shape := CollisionShape3D.new()
var _bubble: MeshInstance3D
var _overlay: StandardMaterial3D
var _reveal: MeshInstance3D
var _lean := Vector3.ZERO


func setup(a: Vector3, b := Vector3.INF, ground := Callable()) -> void:
	_a = a
	moving = b != Vector3.INF
	_b = b if moving else a
	height_at = ground
	position = a
	_phase = randf() * TAU


func _ready() -> void:
	add_to_group("combatants")
	collision_layer = Combat.TARGET_LAYER
	collision_mask = 0
	sync_to_physics = false
	var c := CapsuleShape3D.new()
	c.radius = body_radius
	c.height = 1.9
	_shape.shape = c
	_shape.position.y = 1.1
	add_child(_shape)
	_body = MaterialLibrary.instance("target_bot")
	_body.visibility_range_end = 220.0
	add_child(_body)
	_overlay = StandardMaterial3D.new()
	_overlay.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_overlay.albedo_color = Color(1, 1, 1, 0)
	_bar = HealthBar3D.new()
	_bar.position.y = 2.38
	add_child(_bar)
	health.setup(hp, shield)
	health.infinite = endless
	add_child(health)
	health.died.connect(_on_died)
	_bar.bind(health)
	if shield > 0.0:
		_bubble = MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = 0.95
		s.height = 2.4
		s.radial_segments = 24
		s.rings = 12
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(0.3, 0.68, 1.0, 0.22)
		m.rim_enabled = true
		s.material = m
		_bubble.mesh = s
		_bubble.position.y = 1.15
		_bubble.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_bubble)
		health.shield_broken.connect(func() -> void:
			_bubble.visible = false
			Sfx.play_at("shield_break", center(), -2)
			Effects.instance.burst(center(), Color(0.35, 0.7, 1.0), 1.8))
	if head_only:
		health.filters = [func(amount: float, _f: Vector3) -> float: return amount if _head_hit else 0.0]


var _head_hit := false


func center() -> Vector3:
	return global_position + Vector3.UP * 1.2


func head_position() -> Vector3:
	return global_position + Vector3.UP * 1.84


func is_head(p: Vector3) -> bool:
	_head_hit = p.y > global_position.y + 1.62
	return _head_hit


func set_revealed(on: bool) -> void:
	_reveal = Reveal.toggle(self, _body, _reveal, on)


func push(_impulse: Vector3) -> void:
	_lean.x = -0.6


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
		var yaw := _body.rotation.y
		var cam := get_viewport().get_camera_3d()
		if cam:
			var to := cam.global_position - global_position
			yaw = lerp_angle(yaw, atan2(to.x, to.z), 0.05)
		_body.rotation = Vector3(_lean.x, yaw, _lean.z)


## Visual reaction; damage itself is resolved by Combat.hit.
func on_hit(_dealt: float, _at: Vector3) -> void:
	_lean.x = -0.32
	if health.is_alive():
		_overlay.albedo_color = Color(1, 0.75, 0.6, 0.75)
		_body.material_overlay = _overlay
		var tw := create_tween()
		tw.tween_property(_overlay, "albedo_color:a", 0.0, 0.16)
		tw.tween_callback(func() -> void: _body.material_overlay = null)


func _on_died() -> void:
	_shape.set_deferred("disabled", true)
	_bar.visible = false
	set_revealed(false)
	Effects.instance.burst(global_position + Vector3.UP * 1.2, Color(1, 0.45, 0.1), 2.2)
	Effects.instance.burst(global_position + Vector3.UP * 0.6, Color(0.25, 1, 0.45), 1.3)
	Sfx.play_at("eliminate", global_position, 2, 0.03)
	target_eliminated.emit(self)
	var tw := create_tween().set_parallel()
	tw.tween_property(_body, "scale", Vector3(1.25, 0.02, 1.25), 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_property(_body, "rotation:y", _body.rotation.y + 5.0, 0.2)
	tw.chain().tween_callback(func() -> void: _body.visible = false)
	if respawn_enabled:
		get_tree().create_timer(RESPAWN_TIME, false).timeout.connect(_respawn)


func _respawn() -> void:
	health.restore()
	_bar.visible = true
	_body.visible = true
	_body.material_overlay = null
	_body.scale = Vector3.ONE * 0.05
	if _bubble:
		_bubble.visible = true
	_shape.set_deferred("disabled", false)
	var tw := create_tween()
	tw.tween_property(_body, "scale", Vector3.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Effects.instance.burst(global_position + Vector3.UP * 0.4, Color(0.2, 1, 0.45), 1.0)
