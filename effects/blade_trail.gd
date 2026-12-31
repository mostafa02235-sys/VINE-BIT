class_name BladeTrail
extends MeshInstance3D
## Ribbon that follows a sword edge while `emitting`.

const LIFE := 0.16
var base: Node3D
var tip: Node3D
var emitting := false
var color := Color(0.62, 0.22, 1.0)
var _pts: Array = []
var _im := ImmediateMesh.new()


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	mesh = _im
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	material_override = MaterialLibrary.vertex_glow()
	extra_cull_margin = 8.0


func _process(delta: float) -> void:
	for p: Array in _pts:
		p[2] += delta
	# a rush covers many metres and must not fill the screen: cut when the grip itself travels
	while not _pts.is_empty() and (_pts[0][2] > LIFE or _pts[0][0].distance_to(_pts[-1][0]) > 1.6):
		_pts.pop_front()
	if emitting and is_instance_valid(tip):
		_pts.append([base.global_position.lerp(tip.global_position, 0.25), tip.global_position, 0.0])
	_im.clear_surfaces()
	if _pts.size() < 2:
		return
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for p: Array in _pts:
		var a := 1.0 - float(p[2]) / LIFE
		_im.surface_set_color(Color(color, 0.0))
		_im.surface_add_vertex(p[0])
		_im.surface_set_color(Color(color.lightened(0.4), a * 0.85))
		_im.surface_add_vertex(p[1])
	_im.surface_end()
