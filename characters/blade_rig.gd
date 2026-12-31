class_name BladeRig
extends Node3D
## RAVEN's sword edges: motion trails plus the large energy blades of PHANTOM BLADES.
## Works on the body and on the first-person arms (both provide `hand_marker`).

static var _phantom: ArrayMesh
var _trails: Array[BladeTrail] = []
var _phantoms: Array[MeshInstance3D] = []


func setup(host: Node3D) -> void:
	var sk: Skeleton3D = host.skeleton
	for s in ["l", "r"]:
		var x := 0.792 if s == "l" else -0.792
		var b: Node3D = host.hand_marker(s, Vector3(x, 1.426, 0.08))
		var t: Node3D = host.hand_marker(s, Vector3(x, 1.405, 1.02))
		var trail := BladeTrail.new()
		trail.base = b
		trail.tip = t
		add_child(trail)
		_trails.append(trail)
		var p := MeshInstance3D.new()
		p.mesh = _phantom_mesh()
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		b.add_child(p)
		var rest := sk.get_bone_global_rest(sk.find_bone("hand_" + s)).basis.inverse()
		p.basis = rest * Basis.looking_at(Vector3(0, -0.02, 1).normalized(), Vector3.UP)
		p.visible = false
		_phantoms.append(p)


func trail(on: bool) -> void:
	for t in _trails:
		t.emitting = on


func phantom(on: bool) -> void:
	for i in _phantoms.size():
		var p := _phantoms[i]
		var full := p.basis.orthonormalized()
		if on:
			p.visible = true
		var tw := create_tween()
		tw.tween_method(func(k: float) -> void: p.basis = full.scaled_local(Vector3.ONE * k), 0.05 if on else 1.0, 1.0 if on else 0.05, 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		if not on:
			tw.tween_callback(func() -> void: p.visible = false)
		var t := _trails[i]
		t.tip.position = t.base.position + (t.tip.position - t.base.position).normalized() * (1.75 if on else 0.95)


func set_shown(on: bool) -> void:
	for t in _trails:
		t.visible = on
	for p in _phantoms:
		p.layers = 1 if on else 0


## Large energy blade along -Z: bright core, soft purple edge.
static func _phantom_mesh() -> ArrayMesh:
	if _phantom:
		return _phantom
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var prof := [[0.0, 0.05], [0.12, 0.15], [1.15, 0.13], [1.55, 0.07], [1.78, 0.0]]
	for plane in 2:
		for i in prof.size() - 1:
			for q in [[-1.0, 0.0], [0.0, 1.0]]:
				for k in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
					var p: Array = prof[i + k[0]]
					var side: float = q[k[1]]
					st.set_color(Color(0.95, 0.85, 1.0, 0.95) if side == 0.0 else Color(0.55, 0.12, 1.0, 0.25))
					var o := side * float(p[1])
					st.add_vertex(Vector3(o * (0.35 if plane == 0 else 0.0), o * (0.0 if plane == 0 else 1.0), -float(p[0])))
	st.set_material(MaterialLibrary.vertex_glow())
	_phantom = st.commit()
	return _phantom
