class_name HealthBar3D
extends MeshInstance3D
## Billboard health bar (with a blue shield part) above robots.

static var _quad: QuadMesh
var _health: HealthComponent
var _lag := 1.0


func _init() -> void:
	if _quad == null:
		_quad = QuadMesh.new()
		_quad.size = Vector2(1.25, 0.13)
		var m := ShaderMaterial.new()
		m.shader = load("res://environments/shaders/health_bar.gdshader")
		m.render_priority = 5
		_quad.material = m
	mesh = _quad
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visibility_range_end = 75.0
	extra_cull_margin = 3.0


func bind(h: HealthComponent) -> void:
	_health = h


func _process(delta: float) -> void:
	if _health == null or not visible:
		return
	var f := _health.health / _health.max_health
	_lag = maxf(move_toward(_lag, f, delta * 0.9), f)
	set_instance_shader_parameter("fill", f)
	set_instance_shader_parameter("lag", _lag)
	set_instance_shader_parameter("shield", _health.shield / _health.max_shield if _health.max_shield > 0.0 else 0.0)
