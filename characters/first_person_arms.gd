class_name FirstPersonArms
extends Node3D
## Lightweight view model for first person: the same rig showing only sleeves and gloves.

var _anim: AnimationPlayer
var _kick := 0.0
var _sway := Vector2.ZERO
var _bob := 0.0
const REST := Vector3(0.07, -1.72, 0.20)


func setup(hero: HeroData) -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var m: Node3D = hero.model.instantiate()
	add_child(m)
	m.rotation.y = PI
	for i: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
		i.visible = i.name.begins_with("FPArms")
		i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		i.extra_cull_margin = 4.0
	_anim = m.find_children("*", "AnimationPlayer", true, false)[0]
	_anim.play("AimIdle")
	position = REST
	visible = false


func attack() -> void:
	_kick = 1.0


func update(delta: float, look: Vector2, speed: float, grounded: bool, recharge: float) -> void:
	_kick = move_toward(_kick, 0.0, delta * 5.5)
	_sway = _sway.lerp(look.limit_length(0.05), 1.0 - exp(-10.0 * delta))
	_bob += delta * speed * 1.55
	var amp := clampf(speed / 9.0, 0, 1) * 0.022 * (1.0 if grounded else 0.0)
	var k := _kick * _kick
	position = REST + Vector3(_sway.x * 0.6 + cos(_bob) * amp, -absf(sin(_bob)) * amp + _sway.y * 0.6 - recharge * 0.16, k * 0.10)
	rotation = Vector3(k * 0.05 - recharge * 0.12, 0, _sway.x * 0.5)
