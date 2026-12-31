class_name HeroVisual
extends Node3D
## The visible hero: model, animation blend tree, floating orbs. Used by gameplay and the lobby.

const LOOPS := ["Idle", "Walk", "Run", "Sprint", "Fall", "CrouchIdle", "CrouchWalk", "AimIdle", "Dance", "IdleFoldArms"]
const UPPER := ["spine_02", "spine_03", "neck_01", "Head", "clavicle", "upperarm", "lowerarm", "hand", "index", "middle", "ring", "pinky", "thumb"]
## Metres per second each clip covers at normal playback speed (measured by tests/measure_strides.gd).
const STRIDE := {"Walk": 1.02, "Run": 6.08, "Sprint": 8.79, "CrouchWalk": 0.75}

var hero: HeroData
var model: Node3D
var skeleton: Skeleton3D
var player: AnimationPlayer
var tree: AnimationTree
var pose: HeroPoseModifier
var orbs: HeroOrbs
var _state := ""
var _speed := 0.0
var _aim := 0.0
var _meshes: Array[MeshInstance3D] = []
var _flash: StandardMaterial3D
var _flash_tween: Tween


func setup(data: HeroData, with_orbs := true) -> void:
	hero = data
	model = data.model.instantiate()
	add_child(model)
	skeleton = model.find_children("*", "Skeleton3D", true, false)[0]
	player = model.find_children("*", "AnimationPlayer", true, false)[0]
	for m: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if m.name.begins_with("FPArms"):
			m.visible = false
			m.queue_free()
		else:
			_meshes.append(m)
			_polish(m)
	for n: String in LOOPS:
		if player.has_animation(n):
			player.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	pose = HeroPoseModifier.new()
	skeleton.add_child(pose)
	_build_tree()
	if with_orbs:
		orbs = HeroOrbs.new()
		add_child(orbs)
	_flash = StandardMaterial3D.new()
	_flash.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flash.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_flash.blend_mode = BaseMaterial3D.BLEND_MODE_ADD


static func _polish(m: MeshInstance3D) -> void:
	for i in m.mesh.get_surface_count():
		var mat := m.mesh.surface_get_material(i) as StandardMaterial3D
		if mat:
			mat.rim_enabled = true
			mat.rim = 0.12 if mat.resource_name.contains("Hair") else 0.35
			mat.rim_tint = 0.4
			mat.emission_energy_multiplier = 2.4 if mat.resource_name == "StrikerOutfit" else mat.emission_energy_multiplier
			if mat.resource_name.contains("Superhero"):
				mat.roughness = 0.62


func _build_tree() -> void:
	var bt := AnimationNodeBlendTree.new()
	bt.add_node("ground", _space([["Idle", 0.0], ["Walk", 1.1], ["Run", 6.0], ["Sprint", 9.0]]))
	bt.add_node("ground_ts", AnimationNodeTimeScale.new())
	bt.connect_node("ground_ts", 0, "ground")
	bt.add_node("crouch", _space([["CrouchIdle", 0.0], ["CrouchWalk", 3.0]]))
	bt.add_node("crouch_ts", AnimationNodeTimeScale.new())
	bt.connect_node("crouch_ts", 0, "crouch")
	var st := AnimationNodeTransition.new()
	st.xfade_time = 0.16
	st.allow_transition_to_self = true
	var states := {"ground": "ground_ts", "crouch": "crouch_ts", "jump": "jump_a", "fall": "fall_a", "land": "land_a", "dead": "dead_a"}
	st.input_count = states.size()
	bt.add_node("state", st)
	for a in [["jump_a", "Jump", 0.32, 1.0], ["fall_a", "Fall", 0.0, 0.0], ["land_a", "Land", 0.12, 0.8], ["dead_a", "Eliminated", 0.0, 0.0]]:
		var an := AnimationNodeAnimation.new()
		an.animation = a[1]
		if a[3] > 0.0:
			an.use_custom_timeline = true
			an.stretch_time_scale = false
			an.start_offset = a[2]
			an.timeline_length = a[3]
		bt.add_node(a[0], an)
	var idx := 0
	for s: String in states:
		st.set_input_name(idx, s)
		st.set_input_reset(idx, not s in ["ground", "crouch"])
		bt.connect_node("state", idx, states[s])
		idx += 1
	var upper := _upper_tracks()
	var prev := "state"
	# aim stance, attack, recharge and hit reactions are layered on the upper body
	var aim := AnimationNodeBlend2.new()
	_filter(aim, upper)
	var aim_a := AnimationNodeAnimation.new()
	aim_a.animation = "AimIdle"
	bt.add_node("aim_a", aim_a)
	bt.add_node("aim", aim)
	bt.connect_node("aim", 0, prev)
	bt.connect_node("aim", 1, "aim_a")
	prev = "aim"
	for shot in [["recharge", "Recharge", 0.24, 0.12, 0.25], ["attack", "Attack", 1.7, 0.03, 0.14], ["hit", "Hit", 1.0, 0.04, 0.15], ["emote", "PunchCross", 1.0, 0.2, 0.3]]:
		var a := AnimationNodeAnimation.new()
		a.animation = shot[1]
		var ts := AnimationNodeTimeScale.new()
		var one := AnimationNodeOneShot.new()
		one.fadein_time = shot[3]
		one.fadeout_time = shot[4]
		if shot[0] != "emote":
			_filter(one, upper)
		bt.add_node(shot[0] + "_a", a)
		bt.add_node(shot[0] + "_ts", ts)
		bt.add_node(shot[0], one)
		bt.connect_node(shot[0] + "_ts", 0, shot[0] + "_a")
		bt.connect_node(shot[0], 0, prev)
		bt.connect_node(shot[0], 1, shot[0] + "_ts")
		prev = shot[0]
	bt.connect_node("output", 0, prev)
	tree = AnimationTree.new()
	tree.tree_root = bt
	add_child(tree)
	tree.anim_player = tree.get_path_to(player)
	tree.active = true
	tree.set("parameters/recharge_ts/scale", 0.3)
	tree.set("parameters/attack_ts/scale", 1.7)
	set_state("ground")


func _space(points: Array) -> AnimationNodeBlendSpace1D:
	var s := AnimationNodeBlendSpace1D.new()
	s.min_space = 0.0
	s.max_space = 9.0
	s.sync = true
	for p: Array in points:
		var a := AnimationNodeAnimation.new()
		a.animation = p[0]
		s.add_blend_point(a, p[1])
	return s


func _upper_tracks() -> Array[NodePath]:
	var out: Array[NodePath] = []
	var a := player.get_animation("Run")
	for t in a.get_track_count():
		var path := a.track_get_path(t)
		var bone := path.get_concatenated_subnames()
		for u: String in UPPER:
			if bone.begins_with(u) and not out.has(path):
				out.append(path)
	return out


func _filter(n: AnimationNode, paths: Array[NodePath]) -> void:
	n.filter_enabled = true
	for p in paths:
		n.set_filter_path(p, true)


func set_state(s: String) -> void:
	if s == _state:
		return
	_state = s
	tree.set("parameters/state/transition_request", s)


## local_velocity: x right, z forward (aim space). Call once per physics frame.
func locomotion(local_velocity: Vector2, aiming: bool, pitch: float, delta: float) -> void:
	var speed := local_velocity.length()
	_speed = lerpf(_speed, speed, 1.0 - exp(-14.0 * delta))
	tree.set("parameters/ground/blend_position", _speed)
	tree.set("parameters/crouch/blend_position", _speed)
	var backwards := false
	var yaw := 0.0
	if speed > 0.4:
		yaw = atan2(-local_velocity.x, local_velocity.y)
		backwards = absf(yaw) > deg_to_rad(105.0)
		if backwards:
			yaw = wrapf(yaw + PI, -PI, PI)
	pose.lower_yaw = lerp_angle(pose.lower_yaw, yaw, 1.0 - exp(-12.0 * delta))
	pose.aim_pitch = lerpf(pose.aim_pitch, pitch * (0.85 if aiming else 0.35), 1.0 - exp(-14.0 * delta))
	var dir := -1.0 if backwards else 1.0
	tree.set("parameters/ground_ts/scale", dir * _rate(_speed) if _speed > 0.3 else 1.0)
	tree.set("parameters/crouch_ts/scale", dir * clampf(_speed / STRIDE.CrouchWalk, 0.7, 2.4) if _speed > 0.3 else 1.0)
	_aim = move_toward(_aim, 1.0 if aiming else 0.0, delta * (9.0 if aiming else 3.5))
	tree.set("parameters/aim/blend_amount", _aim)


## Playback rate that keeps the feet planted for the current blend of walk / run / sprint.
func _rate(v: float) -> float:
	var stride: float
	if v < 1.1:
		stride = STRIDE.Walk
	elif v < 6.0:
		stride = lerpf(STRIDE.Walk, STRIDE.Run, (v - 1.1) / 4.9)
	else:
		stride = lerpf(STRIDE.Run, STRIDE.Sprint, clampf((v - 6.0) / 3.0, 0, 1))
	return clampf(v / stride, 0.6, 1.7)


func fire(node: String, clip := "") -> void:
	if clip != "":
		((tree.tree_root as AnimationNodeBlendTree).get_node(node + "_a") as AnimationNodeAnimation).animation = clip
	tree.set("parameters/%s/request" % node, AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


func stop(node: String) -> void:
	tree.set("parameters/%s/request" % node, AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)


func flash(color: Color) -> void:
	_flash.albedo_color = color
	for m in _meshes:
		m.material_overlay = _flash
	if _flash_tween:
		_flash_tween.kill()
	_flash_tween = create_tween()
	_flash_tween.tween_property(_flash, "albedo_color", Color(0, 0, 0, 0), 0.22)
	_flash_tween.tween_callback(func() -> void:
		for m in _meshes:
			m.material_overlay = null)


## First person keeps only the shadow of the full body.
func set_shadow_only(on: bool) -> void:
	for m in _meshes:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if on else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	if orbs:
		orbs.visible = not on
