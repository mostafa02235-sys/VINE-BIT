class_name HeroVisual
extends Node3D
## The visible hero: model, layered animation tree, weapon rig and transformations.
## Fully driven by HeroData, so gameplay, lobby and previews share it.

signal clip_fired(layer: String, clip: String, speed: float)
signal clip_stopped(layer: String)
signal pose_held(clip: String)

const LOOPS := ["Idle", "Walk", "Run", "Sprint", "Fall", "CrouchIdle", "CrouchWalk", "AimIdle", "Dance", "IdleFoldArms", "BowIdle", "PistolIdle", "BladeIdle", "Deflect"]
const UPPER := ["spine_02", "spine_03", "neck_01", "Head", "clavicle", "upperarm", "lowerarm", "hand", "index", "middle", "ring", "pinky", "thumb"]
## Metres per second each clip covers at normal playback speed (measured by tests/measure_strides.gd).
const STRIDE := {"Walk": 1.02, "Run": 6.08, "Sprint": 8.79, "CrouchWalk": 0.75}
const SMOKE_COLOR := Color(0.03, 0.0, 0.01, 0.75)

var hero: HeroData
var model: Node3D
var skeleton: Skeleton3D
var player: AnimationPlayer
var tree: AnimationTree
var pose: HeroPoseModifier
var orbs: HeroOrbs
var bow: BowRig
var bow_draw := 0.0
var blades: BladeRig
var fp_blades: BladeRig ## the same swords in the first-person view, set by FirstPersonArms
var shadow := false
var _hands := {}
var _state := ""
var _speed := 0.0
var _aim := 0.0
var _held := ""
var _meshes: Array[MeshInstance3D] = []
var _cloth: ShaderMaterial
var _flash: StandardMaterial3D
var _flash_tween: Tween
var _shadow_mat: ShaderMaterial
var _shadow_tween: Tween
var _smoke: GPUParticles3D
var _eye_glow: Array[MeshInstance3D] = []


func setup(data: HeroData) -> void:
	hero = data
	model = data.model.instantiate()
	model.scale = Vector3.ONE * data.model_scale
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
			if m.name.begins_with("Cape"):
				_cloth = ShaderMaterial.new()
				_cloth.shader = load("res://environments/shaders/cloth.gdshader")
				m.material_override = _cloth
	load_clips(player, data)
	for s in ["l", "r"]:
		var a := BoneAttachment3D.new()
		a.bone_name = "hand_" + s
		skeleton.add_child(a)
		_hands[s] = a
	pose = HeroPoseModifier.new()
	skeleton.add_child(pose)
	_build_tree()
	_flash = StandardMaterial3D.new()
	_flash.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flash.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_flash.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	match data.weapon:
		"orbs":
			orbs = HeroOrbs.new()
			add_child(orbs)
		"bow":
			bow = BowRig.new()
			add_child(bow)
			bow.setup(self)
		"blades":
			blades = BladeRig.new()
			add_child(blades)
			blades.setup(self)


## Loop flags plus the shared clip library, for any AnimationPlayer showing this hero.
static func load_clips(ap: AnimationPlayer, data: HeroData) -> void:
	if data.extra_animations:
		var root := data.extra_animations.instantiate()
		var src: AnimationPlayer = root.find_children("*", "AnimationPlayer", true, false)[0]
		var lib := ap.get_animation_library("")
		for n in src.get_animation_list():
			if not lib.has_animation(n):
				lib.add_animation(n, src.get_animation(n))
		root.free()
	if ap.has_animation("BowDraw") and not ap.has_animation("BowHold"):
		var hold: Animation = ap.get_animation("BowDraw").duplicate()
		hold.length = 60.0 # stays on the last key while the string is held
		ap.get_animation_library("").add_animation("BowHold", hold)
	for n: String in LOOPS:
		if ap.has_animation(n):
			ap.get_animation(n).loop_mode = Animation.LOOP_LINEAR


static func _polish(m: MeshInstance3D) -> void:
	for i in m.mesh.get_surface_count():
		var mat := m.mesh.surface_get_material(i) as StandardMaterial3D
		if mat:
			mat.rim_enabled = true
			mat.rim = 0.12 if mat.resource_name.contains("Hair") else 0.35
			mat.rim_tint = 0.4
			if mat.resource_name.ends_with("Outfit"):
				mat.emission_energy_multiplier = 2.4
			if mat.resource_name.contains("uperhero"):
				mat.roughness = 0.62


## A point given in the model's rest pose, carried by a hand bone.
func hand_marker(side: String, rest_point: Vector3) -> Node3D:
	var n := Node3D.new()
	_hands[side].add_child(n)
	n.position = skeleton.get_bone_global_rest(skeleton.find_bone("hand_" + side)).affine_inverse() * rest_point
	return n


func hand_position(side: String) -> Vector3:
	return _hands[side].global_position


func clip(key: String) -> String:
	return hero.clips.get(key, "")


func length_of(anim: String) -> float:
	return player.get_animation(anim).length if player.has_animation(anim) else 1.0


func clip_length(key: String) -> float:
	return length_of(clip(key))


# ------------------------------------------------------------------ animation tree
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
	# upper body layers, bottom to top: weapon stance, aim, held pose
	for layer in [["stance", clip("stance")], ["aim", clip("aim")], ["held", clip("aim")]]:
		var b := AnimationNodeBlend2.new()
		_filter(b, upper)
		var a := AnimationNodeAnimation.new()
		a.animation = layer[1] if layer[1] != "" else "Idle"
		bt.add_node(layer[0] + "_a", a)
		bt.add_node(layer[0], b)
		bt.connect_node(layer[0], 0, prev)
		bt.connect_node(layer[0], 1, layer[0] + "_a")
		prev = layer[0]
	# one-shots: draw, recharge, attack, ability, hit (upper body) and full-body moves
	for shot in [["draw", clip("aim"), 0.05, 0.12], ["recharge", clip("recharge"), 0.12, 0.25], ["attack", clip("attack"), 0.03, 0.14], ["ability", clip("attack"), 0.06, 0.2], ["hit", "Hit", 0.04, 0.15], ["full", "PunchCross", 0.05, 0.22], ["emote", "PunchCross", 0.2, 0.3]]:
		var a := AnimationNodeAnimation.new()
		a.animation = shot[1] if shot[1] != "" else "Idle"
		var one := AnimationNodeOneShot.new()
		one.fadein_time = shot[2]
		one.fadeout_time = shot[3]
		if not shot[0] in ["full", "emote"]:
			_filter(one, upper)
		bt.add_node(shot[0] + "_a", a)
		bt.add_node(shot[0] + "_ts", AnimationNodeTimeScale.new())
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
	tree.set("parameters/attack_ts/scale", hero.clips.get("attack_speed", 1.7))
	tree.set("parameters/stance/blend_amount", 1.0 if clip("stance") != "" else 0.0)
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
	tree.set("parameters/stance/blend_amount", 1.0 if clip("stance") != "" and s != "dead" else 0.0)


## local_velocity: x right, z forward (aim space). Call once per physics frame.
func locomotion(local_velocity: Vector2, aiming: bool, pitch: float, delta: float) -> void:
	var speed := local_velocity.length() / hero.model_scale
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
	var held := _held != ""
	pose.aim_pitch = lerpf(pose.aim_pitch, pitch * (0.85 if aiming or held else 0.35), 1.0 - exp(-14.0 * delta))
	var dir := -1.0 if backwards else 1.0
	tree.set("parameters/ground_ts/scale", dir * _rate(_speed) if _speed > 0.3 else 1.0)
	tree.set("parameters/crouch_ts/scale", dir * clampf(_speed / STRIDE.CrouchWalk, 0.7, 2.4) if _speed > 0.3 else 1.0)
	_aim = move_toward(_aim, 1.0 if aiming else 0.0, delta * (9.0 if aiming else 3.5))
	tree.set("parameters/aim/blend_amount", _aim)
	tree.set("parameters/held/blend_amount", move_toward(tree.get("parameters/held/blend_amount"), 1.0 if held else 0.0, delta * 9.0))
	if _cloth:
		_cloth.set_shader_parameter("motion", Vector3(local_velocity.x, 0, local_velocity.y))


## Playback rate that keeps the feet planted for the current blend of walk / run / sprint.
func _rate(v: float) -> float:
	var stride: float
	if v < 1.1:
		stride = STRIDE.Walk
	elif v < 6.0:
		stride = lerpf(STRIDE.Walk, STRIDE.Run, (v - 1.1) / 4.9)
	else:
		stride = lerpf(STRIDE.Run, STRIDE.Sprint, clampf((v - 6.0) / 3.0, 0, 1))
	return clampf(v / stride, 0.6, 1.8)


## Plays a one-shot layer. Empty clip keeps the layer's default; speed 0 keeps its current rate.
func fire(layer: String, anim := "", speed := 0.0) -> void:
	if anim != "":
		if not player.has_animation(anim):
			return
		((tree.tree_root as AnimationNodeBlendTree).get_node(layer + "_a") as AnimationNodeAnimation).animation = anim
	if speed > 0.0:
		tree.set("parameters/%s_ts/scale" % layer, speed)
	tree.set("parameters/%s/request" % layer, AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	clip_fired.emit(layer, ((tree.tree_root as AnimationNodeBlendTree).get_node(layer + "_a") as AnimationNodeAnimation).animation, tree.get("parameters/%s_ts/scale" % layer))


## Stops the running one-shot of a layer on its current frame (bow at full draw).
func freeze(layer: String) -> void:
	tree.set("parameters/%s_ts/scale" % layer, 0.0)


func stop(layer: String) -> void:
	tree.set("parameters/%s/request" % layer, AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)
	clip_stopped.emit(layer)


## Keeps an upper-body pose until called with "" (deflect, menu stances).
func hold_pose(anim: String) -> void:
	_held = anim
	pose_held.emit(anim)
	if anim != "":
		((tree.tree_root as AnimationNodeBlendTree).get_node("held_a") as AnimationNodeAnimation).animation = anim


# ------------------------------------------------------------------ weapon rigs and forms
func blade_trail(on: bool) -> void:
	for b in [blades, fp_blades]:
		if is_instance_valid(b):
			b.trail(on)


func set_phantom_blades(on: bool) -> void:
	for b in [blades, fp_blades]:
		if is_instance_valid(b):
			b.phantom(on)


## STRIKER's ultimate look: the shadow creeps over the body, eyes burn red, smoke pours off.
func set_shadow_form(on: bool) -> void:
	if shadow == on:
		return
	shadow = on
	if _shadow_mat == null:
		_shadow_mat = ShaderMaterial.new()
		_shadow_mat.shader = load("res://environments/shaders/shadow_form.gdshader")
		_shadow_mat.set_shader_parameter("noise_tex", load("res://textures/env/noise.png"))
		_shadow_mat.set_shader_parameter("amount", 0.0)
		_smoke = _shadow_smoke()
		add_child(_smoke)
	_smoke.emitting = on
	if orbs:
		orbs.shadow = on
	for m in _meshes:
		if m.name.begins_with("Eyes"):
			m.material_override = MaterialLibrary.glow(Color(1.0, 0.05, 0.03), 5.0) if on else null
		elif on:
			m.material_overlay = _shadow_mat
	if _shadow_tween:
		_shadow_tween.kill()
	_shadow_tween = create_tween()
	_shadow_tween.tween_method(func(v: float) -> void: _shadow_mat.set_shader_parameter("amount", v), 0.0 if on else 1.0, 1.0 if on else 0.0, 0.7)
	if not on:
		_shadow_tween.tween_callback(func() -> void:
			for m in _meshes:
				if m.material_overlay == _shadow_mat:
					m.material_overlay = null)


func _shadow_smoke() -> GPUParticles3D:
	var g := GPUParticles3D.new()
	g.amount = 46
	g.lifetime = 1.3
	g.local_coords = false
	g.emitting = false
	g.amount_ratio = Settings.detail("particles")
	g.visibility_aabb = AABB(Vector3(-6, -3, -6), Vector3(12, 9, 12))
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(0.35, 0.85, 0.3)
	m.emission_shape_offset = Vector3(0, 0.95, 0)
	m.direction = Vector3.UP
	m.spread = 50
	m.gravity = Vector3(0, 0.9, 0)
	m.initial_velocity_min = 0.2
	m.initial_velocity_max = 0.8
	m.angle_min = -180
	m.angle_max = 180
	m.angular_velocity_min = -50
	m.angular_velocity_max = 50
	m.scale_min = 0.5
	m.scale_max = 1.3
	var gr := Gradient.new()
	gr.set_color(0, Color(SMOKE_COLOR, 0.0))
	gr.set_color(1, Color(0.12, 0.0, 0.01, 0.0))
	gr.add_point(0.25, SMOKE_COLOR)
	var gt := GradientTexture1D.new()
	gt.gradient = gr
	m.color_ramp = gt
	g.process_material = m
	var q := QuadMesh.new()
	q.size = Vector2(0.9, 0.9)
	q.material = MaterialLibrary.fx("fx_smoke", Color.WHITE, true, false)
	g.draw_pass_1 = q
	return g


# ------------------------------------------------------------------ feedback
func flash(color: Color) -> void:
	if shadow:
		return
	_flash.albedo_color = color
	for m in _meshes:
		m.material_overlay = _flash
	if _flash_tween:
		_flash_tween.kill()
	_flash_tween = create_tween()
	_flash_tween.tween_property(_flash, "albedo_color", Color(0, 0, 0, 0), 0.22)
	_flash_tween.tween_callback(func() -> void:
		for m in _meshes:
			if m.material_overlay == _flash:
				m.material_overlay = null)


## First person keeps only the shadow of the full body.
func set_shadow_only(on: bool) -> void:
	for m in _meshes:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if on else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for n: Node3D in [orbs, bow, _smoke]:
		if n:
			n.visible = not on
	if blades:
		blades.set_shown(not on)
