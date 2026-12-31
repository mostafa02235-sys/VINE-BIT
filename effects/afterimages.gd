class_name Afterimages
extends Node3D
## Three frozen copies of the hero that fade out behind fast moves (dash, rush, Shadow Ghost).
## The copies share the hero's meshes; only their bone poses are stored.

const COUNT := 3
const LIFE := 0.38
var _ghosts: Array = []
var _next := 0
var _wait := 0.0
var _left := 0.0
var _source: Skeleton3D
var _scale := 1.0
var _request := false


func setup(visual: HeroVisual) -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_source = visual.skeleton
	_scale = visual.hero.model_scale
	for i in COUNT:
		var m: Node3D = visual.hero.model.instantiate()
		var mat := ShaderMaterial.new()
		mat.shader = load("res://environments/shaders/afterimage.gdshader")
		for c: Node in m.find_children("*", "", true, false):
			if c is AnimationPlayer:
				c.queue_free()
			elif c is MeshInstance3D:
				if c.name.begins_with("Outfit") or c.name.begins_with("Hair"):
					c.material_override = mat
					c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				else:
					c.queue_free()
		m.top_level = true
		m.visible = false
		add_child(m)
		_ghosts.append({"root": m, "sk": m.find_children("*", "Skeleton3D", true, false)[0], "mat": mat, "life": 0.0})
	visual.last_modifier().modification_processed.connect(_on_pose)


## Leaves copies for `seconds`.
func start(seconds: float, color: Color) -> void:
	if Settings.get_value("reduced_effects") or Settings.get_value("quality") == 0:
		return
	if _left <= 0.0:
		_wait = 0.0
	_left = maxf(_left, seconds)
	for g: Dictionary in _ghosts:
		(g.mat as ShaderMaterial).set_shader_parameter("tint", color)


func stop() -> void:
	_left = 0.0


func _process(delta: float) -> void:
	if _left > 0.0 and is_visible_in_tree():
		_left -= delta
		_wait -= delta
		if _wait <= 0.0:
			_wait = LIFE / COUNT
			_request = true
	for g: Dictionary in _ghosts:
		if g.life > 0.0:
			g.life -= delta
			(g.mat as ShaderMaterial).set_shader_parameter("alpha", clampf(g.life / LIFE, 0, 1))
			g.root.visible = g.life > 0.0


## Inside this signal the skeleton still holds the final pose, procedural layers included.
func _on_pose() -> void:
	if not _request:
		return
	_request = false
	var g: Dictionary = _ghosts[_next]
	_next = (_next + 1) % COUNT
	var sk: Skeleton3D = g.sk
	for b in _source.get_bone_count():
		sk.set_bone_pose(b, _source.get_bone_pose(b))
	g.root.global_transform = _root_transform(g)
	g.life = LIFE
	g.root.visible = true


func _root_transform(g: Dictionary) -> Transform3D:
	var local: Transform3D = (g.root as Node3D).global_transform.affine_inverse() * (g.sk as Skeleton3D).global_transform
	return _source.global_transform * local.affine_inverse()
