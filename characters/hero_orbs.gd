class_name HeroOrbs
extends Node3D
## STRIKER's three floating billiard orbs.

const COUNT := 3
var _orbs: Array[MeshInstance3D] = []
var _t := 0.0
var radius := 0.62
var height := 1.12
var shadow := false ## faster, wider orbit during Shadow Ghost


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var mesh := SphereMesh.new()
	mesh.radius = 0.062
	mesh.height = 0.124
	mesh.radial_segments = 24
	mesh.rings = 12
	mesh.material = MaterialLibrary.material("orb")
	var halo := QuadMesh.new()
	halo.size = Vector2(0.36, 0.36)
	halo.material = MaterialLibrary.fx("fx_soft", Color(1.0, 0.22, 0.06, 0.55), false)
	for i in COUNT:
		var o := MeshInstance3D.new()
		o.mesh = mesh
		var h := MeshInstance3D.new()
		h.mesh = halo
		h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		o.add_child(h)
		add_child(o)
		_orbs.append(o)


func _process(delta: float) -> void:
	_t += delta * (3.2 if shadow else 1.0)
	radius = lerpf(radius, 0.85 if shadow else 0.62, 1.0 - exp(-4.0 * delta))
	for i in COUNT:
		var a := _t * 0.9 + TAU * i / COUNT
		_orbs[i].position = Vector3(cos(a) * radius, height + sin(_t * 1.7 + i * 2.1) * 0.13, sin(a) * radius)
		_orbs[i].rotation = Vector3(_t * 1.3 + i, _t * 0.8, 0)
