class_name FirstPersonArms
extends Node3D
## Lightweight view model for first person: the hero's own arms and weapon on the camera.

var _hero: HeroData
var _anim: AnimationPlayer
var _model: Node3D
var _kick := 0.0
var _sway := Vector2.ZERO
var _bob := 0.0
var _busy := 0.0
var _run := 0.0
var _wall := 0.0
var _air := 0.0
var _t := 0.0
var _visual: HeroVisual
var _hands := {}
var _rig: Node3D
var skeleton: Skeleton3D
var bow_draw := 0.0
var _orbs: Array[MeshInstance3D] = []


func setup(hero: HeroData, visual: HeroVisual) -> void:
	_hero = hero
	_visual = visual
	_busy = 0.0
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if _rig:
		_rig.free()
		_rig = null
	if _model:
		_model.free()
	_model = hero.model.instantiate()
	add_child(_model)
	_model.rotation.y = PI
	for i: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		i.visible = i.name.begins_with("FPArms")
		i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		i.extra_cull_margin = 4.0
		for k in i.mesh.get_surface_count():
			var dressed := HeroVisual.dress_material(i.mesh.surface_get_material(k), hero) if i.visible else null
			if dressed:
				dressed.set_shader_parameter("first_person", 1.0)
				i.set_surface_override_material(k, dressed)
	_anim = _model.find_children("*", "AnimationPlayer", true, false)[0]
	HeroVisual.load_clips(_anim, hero)
	_anim.play(hero.clips.aim)
	position = hero.first_person_offset
	skeleton = _model.find_children("*", "Skeleton3D", true, false)[0]
	for s in ["l", "r"]:
		_hands[s] = BoneAttachment3D.new()
		_hands[s].bone_name = "hand_" + s
		skeleton.add_child(_hands[s])
	_orbs.clear()
	match hero.weapon:
		"orbs":
			for side in ["l", "r"]:
				_orbs.append(_orb(side))
		"bow": _rig = BowRig.new()
		"blades": _rig = BladeRig.new()
	if _rig:
		add_child(_rig)
		_rig.setup(self)
	visual.fp_blades = _rig as BladeRig
	visual.clip_fired.connect(_on_clip)
	visual.clip_stopped.connect(func(_layer: String) -> void: rest())
	visual.pose_held.connect(func(clip: String) -> void:
		if clip == "":
			rest()
		else:
			play(clip)
			_busy = INF)
	show_view(visible)


func hand_marker(side: String, rest_point: Vector3) -> Node3D:
	var n := Node3D.new()
	_hands[side].add_child(n)
	n.position = skeleton.get_bone_global_rest(skeleton.find_bone("hand_" + side)).affine_inverse() * rest_point
	return n


## STRIKER sees a small fireball hovering over each palm.
func _orb(side: String) -> MeshInstance3D:
	var o := MeshInstance3D.new()
	var m := SphereMesh.new()
	m.radius = 0.034
	m.height = 0.068
	m.radial_segments = 20
	m.rings = 10
	m.material = MaterialLibrary.material("orb")
	o.mesh = m
	o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var x := 0.78 if side == "l" else -0.78
	hand_marker(side, Vector3(x, 1.375, 0.06)).add_child(o)
	return o


## Shows the weapon off: the hero's flourish clip, or a slow turn for the others.
func inspect() -> void:
	play({"orbs": "Recharge", "bow": "BowDraw", "blaster": "PistolReload", "blades": "Deflect"}[_hero.weapon], 0.7)
	if _busy > 1000.0:
		_busy = 1.4


func show_view(on: bool) -> void:
	visible = on
	if _rig is BladeRig:
		_rig.set_shown(on)


## The arms follow the body's upper-body clips. Orbs and blaster only recoil.
func _on_clip(layer: String, clip: String, speed: float) -> void:
	if layer in ["hit", "emote"]:
		return
	if layer == "attack" and _hero.weapon in ["orbs", "blaster"]:
		if _busy > 0.0:
			rest()
			_anim.advance(0.15)
		kick()
		return
	play(clip, speed)


## Mirrors what the third-person body plays; the aim pose returns on its own.
func play(clip: String, speed := 1.0) -> void:
	if _anim.has_animation(clip):
		_anim.play(clip, 0.06, speed)
		_busy = _anim.get_animation(clip).length / speed if _anim.get_animation(clip).loop_mode == Animation.LOOP_NONE else INF


func rest() -> void:
	_busy = 0.0
	_anim.play(_hero.clips.aim, 0.15)


func kick(amount := 1.0) -> void:
	_kick = amount


func kick_amount() -> float:
	return _kick


func update(delta: float, look: Vector2, speed: float, grounded: bool, recharge: float, sprinting := false, wall := 0.0) -> void:
	if _busy > 0.0 and _busy < 1000.0:
		_busy -= delta
		if _busy <= 0.0:
			rest()
	bow_draw = _visual.bow_draw
	var motion: float = Settings.get_value("camera_motion")
	_kick = move_toward(_kick, 0.0, delta * 5.5)
	_sway = _sway.lerp(look.limit_length(0.05) * motion, 1.0 - exp(-10.0 * delta))
	_bob += delta * speed * 1.55
	_run = lerpf(_run, 1.0 if sprinting and _busy <= 0.0 else 0.0, 1.0 - exp(-9.0 * delta))
	_wall = lerpf(_wall, wall, 1.0 - exp(-14.0 * delta))
	_air = lerpf(_air, 0.0 if grounded else 1.0, 1.0 - exp(-8.0 * delta))
	_t += delta
	var amp := clampf(speed / 9.0, 0, 1) * 0.024 * (1.0 if grounded else 0.0) * motion * (1.0 + _run * 0.8)
	var breath := sin(_t * 1.7) * 0.0035
	var k := _kick * _kick
	position = _hero.first_person_offset + Vector3(_sway.x * 0.6 + cos(_bob) * amp, -absf(sin(_bob)) * amp + breath + _sway.y * 0.6 - recharge * 0.10 - _run * 0.05 + _air * 0.03 * motion, k * 0.10 + _wall * 0.34)
	rotation = Vector3(k * 0.05 - recharge * 0.08 - _run * 0.10 - _wall * 0.30, _run * 0.10, _sway.x * 0.5 + cos(_bob) * amp * 0.9)
