class_name BowRig
extends Node3D
## HAWK's moving bowstring and nocked arrow, stretched every frame between limbs and drawing hand.

var _visual: Node3D ## HeroVisual or FirstPersonArms
var _top: Node3D
var _bottom: Node3D
var _front: Node3D
var _fingers: Node3D
var _a: MeshInstance3D
var _b: MeshInstance3D
var _arrow: MeshInstance3D


func setup(v: Node3D) -> void:
	_visual = v
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_top = v.hand_marker("l", Vector3(0.709, 1.426, 0.625))
	_bottom = v.hand_marker("l", Vector3(0.709, 1.426, -0.685))
	_front = v.hand_marker("l", Vector3(0.83, 1.445, -0.03))
	_fingers = v.hand_marker("r", Vector3(-0.80, 1.44, -0.04))
	_a = _line(0.005, Color(0.75, 1.0, 0.85), 1.2)
	_b = _line(0.005, Color(0.75, 1.0, 0.85), 1.2)
	_arrow = _line(0.011, Color(0.22, 1.0, 0.40), 2.6)


func _line(r: float, c: Color, energy: float) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.top_radius = r
	m.bottom_radius = r
	m.height = 1.0
	m.radial_segments = 5
	m.material = MaterialLibrary.glow(c, energy)
	var i := MeshInstance3D.new()
	i.mesh = m
	i.top_level = true
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(i)
	return i


func string_point() -> Vector3:
	return _top.global_position.lerp(_bottom.global_position, 0.5).lerp(_fingers.global_position, smoothstep(0.0, 0.12, _visual.bow_draw))


func _process(_delta: float) -> void:
	var mid := string_point()
	Effects.stretch(_a, _top.global_position, mid)
	Effects.stretch(_b, mid, _bottom.global_position)
	_arrow.visible = _visual.bow_draw > 0.02 and is_visible_in_tree()
	if _arrow.visible:
		Effects.stretch(_arrow, mid, _front.global_position + (_front.global_position - mid).normalized() * 0.12)
	for l in [_a, _b]:
		l.visible = is_visible_in_tree()
