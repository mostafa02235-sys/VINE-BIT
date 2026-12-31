class_name Reveal
## See-through highlight used by SCANNER ARROW.

static var _mat: ShaderMaterial


static func toggle(_owner: Node3D, body: MeshInstance3D, current: MeshInstance3D, on: bool) -> MeshInstance3D:
	if on and current == null:
		if _mat == null:
			_mat = ShaderMaterial.new()
			_mat.shader = load("res://environments/shaders/reveal.gdshader")
			_mat.render_priority = 6
		var m := MeshInstance3D.new()
		m.mesh = body.mesh
		m.material_override = _mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.add_child(m)
		return m
	if not on and current:
		current.queue_free()
		return null
	return current
