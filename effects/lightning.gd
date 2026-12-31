class_name Lightning
extends Node3D
## Flickering arcs around a hero during an ultimate, or one burst of bolts. One mesh, rebuilt
## a few times per second, so the cost is a single draw call.

const STEP := 0.055
var color := Color.WHITE
var arcs := 5
var reach := Vector3(0.55, 0.95, 0.5)
var time_left := 0.0
var _wait := 0.0
var _mesh := ImmediateMesh.new()
var _mat: StandardMaterial3D
var _view := MeshInstance3D.new()


func _ready() -> void:
	_mat = MaterialLibrary.fx("fx_bolt", Color.WHITE, true).duplicate()
	_mat.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
	_view.mesh = _mesh
	_view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_view.extra_cull_margin = 4.0
	add_child(_view)


## Runs for `seconds`; endpoints jump around inside `size` centred on this node.
func start(seconds: float, tint: Color, count := 5, size := Vector3(0.55, 0.95, 0.5)) -> void:
	time_left = seconds
	color = tint
	arcs = count
	reach = size


func stop() -> void:
	time_left = 0.0
	visible = false
	_mesh.clear_surfaces()


func _process(delta: float) -> void:
	if time_left <= 0.0:
		if visible:
			stop()
		return
	time_left -= delta
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = STEP
	_mesh.clear_surfaces()
	if Settings.get_value("reduced_effects") or Settings.get_value("reduced_flash"):
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var eye := to_local(cam.global_position)
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _mat)
	for i in arcs:
		if randf() < 0.35:
			continue
		var a := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * reach
		var b := a + Vector3(randf_range(-1, 1), randf_range(-0.8, 1.2), randf_range(-1, 1)) * reach * 0.95
		var side := (b - a).cross(eye - a).normalized() * randf_range(0.05, 0.13)
		var v := (randi() % 4) / 4.0
		var c := Color(color.lightened(0.35), randf_range(0.6, 1.0))
		for k: Array in [[a - side, 0, 0], [b - side, 1, 0], [b + side, 1, 1], [a - side, 0, 0], [b + side, 1, 1], [a + side, 0, 1]]:
			_mesh.surface_set_color(c)
			_mesh.surface_set_uv(Vector2(k[1], v + k[2] * 0.25))
			_mesh.surface_add_vertex(k[0])
	# keeps the surface valid when every arc was skipped
	for n in 3:
		_mesh.surface_set_color(Color.TRANSPARENT)
		_mesh.surface_add_vertex(Vector3.ZERO)
	_mesh.surface_end()
