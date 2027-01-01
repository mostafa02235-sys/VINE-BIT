class_name AbsoluteShieldDome
extends Node3D
## NOVA's spherical shield. The test is geometric – "did this attack cross the sphere from outside?" –
## so everyone inside can shoot out while nothing hostile gets in.

var team := 0
var owner_hero: Node3D
var radius := 7.0
var health := HealthComponent.new()
var _mat: ShaderMaterial
var _mesh := MeshInstance3D.new()
var _closing := false
var _ripple := 0


func setup(owner_team: int, r: float, hp: float) -> void:
	team = owner_team
	radius = r
	health.setup(hp)


func _ready() -> void:
	add_child(health)
	add_to_group("domes")
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://environments/shaders/shield_dome.gdshader")
	_mat.set_shader_parameter("noise_tex", load("res://textures/env/noise.png"))
	var s := SphereMesh.new()
	s.radius = radius
	s.height = radius * 2.0
	s.radial_segments = 48
	s.rings = 24
	s.material = _mat
	_mesh.mesh = s
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh)
	_mesh.scale = Vector3.ONE * 0.05
	create_tween().tween_property(_mesh, "scale", Vector3.ONE, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	create_tween().tween_method(func(v: float) -> void: _mat.set_shader_parameter("deploy", v), 0.0, 1.0, 0.9)


func contains(p: Vector3) -> bool:
	return global_position.distance_to(p) < radius


func protects(p: Vector3) -> bool:
	return not _closing and contains(p)


func surface_point(from: Vector3) -> Vector3:
	return global_position + (from - global_position).normalized() * radius


## Entry point if a segment enters the dome from outside, else Vector3.INF.
func crossing(a: Vector3, b: Vector3) -> Vector3:
	if _closing or contains(a):
		return Vector3.INF
	var r := Geometry3D.segment_intersects_sphere(a, b, global_position, radius)
	return r[0] if r.size() > 0 else Vector3.INF


func absorb(amount: float, at: Vector3) -> void:
	health.take_damage(amount, at)
	Effects.instance.number(at, str(roundi(amount)), Combat.COLOR_SHIELD, false)
	Sfx.play_at("shield_hit", at, -4, 0.08)
	_mat.set_shader_parameter("hurt", 1.0 - health.ratio())
	# three ripples can run at the same time
	var slot := _ripple
	_ripple = (_ripple + 1) % 3
	_mat.set_shader_parameter("hit_%d" % slot, (at - global_position).normalized())
	create_tween().tween_method(func(v: float) -> void: _mat.set_shader_parameter("wave_%d" % slot, v), 1.0, 0.0, 0.7)


func close() -> void:
	if _closing:
		return
	_closing = true
	remove_from_group("domes")
	var broken := not health.is_alive()
	Sfx.play_at("shield_break" if broken else "ult_end", global_position, 4)
	if broken: # shatter: bursts over the surface while the shell dissolves outwards
		Effects.instance.shards(global_position, Color(1, 0.35, 0.7), radius)
		for i in 5:
			var d := Vector3(sin(i * 2.4), 0.25 + 0.7 * absf(sin(i * 1.7)), cos(i * 2.4)).normalized()
			Effects.instance.burst(global_position + d * radius, Color(1, 0.35, 0.7), 2.0)
	var tw := create_tween().set_parallel()
	tw.tween_property(_mesh, "scale", Vector3.ONE * (1.25 if broken else 0.05), 0.35)
	tw.tween_method(func(v: float) -> void: _mat.set_shader_parameter("dissolve", v), 0.0, 1.0, 0.35)
	tw.chain().tween_callback(queue_free)
