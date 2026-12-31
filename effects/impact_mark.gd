class_name ImpactMark
extends MeshInstance3D
## Pooled wall mark: a thin quad just above the surface that fades out. Cheaper than decals on phones.

const LIFE := 9.0
var _t := LIFE
var _mat: StandardMaterial3D


func _init() -> void:
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	mesh = q
	_mat = StandardMaterial3D.new()
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.render_priority = 1
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visibility_range_end = 60.0
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	visible = false


func is_free() -> bool:
	return _t >= LIFE


func play(pos: Vector3, normal: Vector3, crack: bool, size: float) -> void:
	_t = 0.0
	_mat.albedo_texture = load("res://textures/env/%s.png" % ("fx_crack" if crack else "fx_scorch"))
	_mat.albedo_color = Color(1, 1, 1, 0.9) if crack else Color(0.05, 0.045, 0.045, 0.7)
	var up := Vector3.UP if absf(normal.y) < 0.95 else Vector3.RIGHT
	global_transform = Transform3D(Basis.looking_at(-normal, up).rotated(normal, randf() * TAU).scaled(Vector3.ONE * size), pos + normal * 0.015)
	visible = true
	set_process(true)


func _process(delta: float) -> void:
	_t += delta
	_mat.albedo_color.a = (0.9 if _mat.albedo_color.r > 0.5 else 0.7) * clampf((LIFE - _t) / 2.0, 0, 1)
	if _t >= LIFE:
		visible = false
		set_process(false)
