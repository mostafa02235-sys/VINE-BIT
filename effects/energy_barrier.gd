class_name EnergyBarrier
extends StaticBody3D
## NOVA's deployable wall. Lives on the team barrier layer, which only enemy projectiles test.

const SIZE := Vector3(5.2, 3.0, 0.16)

var team := 0
var owner_hero: Node3D
var health := HealthComponent.new()
var body_radius := 0.1
var _mat: ShaderMaterial
var _closing := false


func setup(owner_team: int, hp: float) -> void:
	team = owner_team
	health.setup(hp)


func _ready() -> void:
	add_child(health)
	add_to_group("barriers")
	collision_layer = Combat.TEAM_BARRIER[team % 2]
	collision_mask = 0
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = SIZE
	cs.shape = b
	cs.position.y = SIZE.y * 0.5
	add_child(cs)
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://environments/shaders/energy_wall.gdshader")
	var q := QuadMesh.new()
	q.size = Vector2(SIZE.x, SIZE.y)
	q.material = _mat
	var m := MeshInstance3D.new()
	m.mesh = q
	m.position.y = SIZE.y * 0.5
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	scale = Vector3(0.05, 0.05, 1)
	create_tween().tween_property(self, "scale", Vector3.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	health.damaged.connect(func(_a: float, _f: Vector3) -> void:
		_mat.set_shader_parameter("hurt", 1.0 - health.ratio())
		_mat.set_shader_parameter("flash", 1.0)
		create_tween().tween_method(func(v: float) -> void: _mat.set_shader_parameter("flash", v), 1.0, 0.0, 0.25))


func center() -> Vector3:
	return global_position + Vector3.UP * SIZE.y * 0.5


func absorb(amount: float, at: Vector3) -> void:
	health.take_damage(amount, at)
	Effects.instance.number(at, str(roundi(amount)), Combat.COLOR_SHIELD, false)


func close() -> void:
	if _closing:
		return
	_closing = true
	collision_layer = 0
	Sfx.play_at("shield_break" if not health.is_alive() else "ult_end", center(), -4)
	Effects.instance.burst(center(), Color(1, 0.35, 0.7), 2.0)
	if not health.is_alive():
		Effects.instance.shards(center(), Color(1, 0.35, 0.7), 1.4)
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector3(1.1, 0.03, 1), 0.2)
	tw.tween_callback(queue_free)
