class_name LobbyStage
extends Node3D
## The 3D half of the lobby: a rooftop headquarters above the city, the hero on the platform,
## traffic, holographic adverts, searchlights, lights and camera.

var hero_root := Node3D.new()
var visual: HeroVisual
var camera := Camera3D.new()
var inspecting := false
var zoom := 0.0 ## 0 = full body, 1 = portrait
var _zoom_now := 0.0
var _inspect_now := 0.0
var _spin := 0.0
var _spin_vel := 0.0
var _idle_in := 7.0
var _last_idle := -1
var _lights: Array[SpotLight3D] = []
var framing := 0.0 ## camera shift for the hero menu, -1..1
var _framing_now := 0.0
var _cars: Array = []
var _rings: Array[Node3D] = []
var _t := 0.0
var _env := Environment.new()
var _key: SpotLight3D
var touching := false
var weapon_view := false ## close look at the weapon
var _weapon_now := 0.0
var _fx := ShaderMaterial.new()
var _boards: Array[Node3D] = []
var _beams: Array[Node3D] = []
var _probe := ReflectionProbe.new()
var _glint: OmniLight3D
var _smile_in := 3.0
var _towers: Array[MultiMesh] = []
var _soft: Array[SpotLight3D] = []
var _face_y := 1.60


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_build_environment()
	add_child(MaterialLibrary.instance("lobby_platform"))
	add_child(MaterialLibrary.instance("lobby_roof"))
	_build_platform_fx()
	add_child(hero_root)
	show_hero(HeroRegistry.hero(GameState.hero_id), false)
	hero_root.rotation.y = 0.28
	_build_city()
	_build_motes()
	camera.fov = 36
	camera.far = 700
	add_child(camera)
	camera.make_current()
	_apply_quality()
	Settings.changed.connect(func(_k: String) -> void: _apply_quality())
	_update_camera(0.0)


func _build_environment() -> void:
	var sky := Sky.new()
	var m := ShaderMaterial.new()
	m.shader = load("res://environments/shaders/night_sky.gdshader")
	m.set_shader_parameter("cloud_tex", load("res://textures/env/clouds.png"))
	sky.sky_material = m
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	_env.background_mode = Environment.BG_SKY
	_env.sky = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color(0.40, 0.52, 0.64)
	_env.ambient_light_energy = 0.60
	_env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	_env.tonemap_mode = Environment.TONE_MAPPER_ACES
	_env.fog_enabled = true
	_env.fog_light_color = Color(0.045, 0.13, 0.19)
	_env.fog_density = 0.0058
	_env.fog_sky_affect = 0.0
	_env.glow_intensity = 0.7
	_env.glow_bloom = 0.04
	_env.glow_hdr_threshold = 1.0
	_env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	var we := WorldEnvironment.new()
	we.environment = _env
	add_child(we)
	_key = _spot(Vector3(2.6, 4.6, 4.2), Color(1.0, 0.95, 0.88), 24.0, true)
	_soft = [_spot(Vector3(-3.6, 3.0, -3.0), Color(0.30, 1.0, 0.62), 22.0)]
	_lights = [_spot(Vector3(3.8, 2.4, -2.8), Color(1.0, 0.25, 0.12), 20.0)]
	_soft.append(_spot(Vector3(-3.2, 1.6, 3.6), Color(0.66, 0.62, 1.0), 8.0))
	for l in _soft:
		l.set_meta("full", l.light_energy)
	# a small light close to the lens puts the spark in the eyes
	_glint = OmniLight3D.new()
	_glint.omni_range = 5.0
	_glint.light_energy = 0.35
	_glint.light_specular = 1.6
	_glint.position = Vector3(0.5, 1.9, 2.6)
	add_child(_glint)
	var moon := DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-32, 28, 0)
	moon.light_color = Color(0.35, 0.80, 0.75)
	moon.light_energy = 0.35
	moon.light_cull_mask = 1
	add_child(moon)


func _spot(pos: Vector3, color: Color, energy: float, shadow := false) -> SpotLight3D:
	var l := SpotLight3D.new()
	l.light_color = color
	l.light_energy = energy
	l.spot_range = 12
	l.spot_angle = 30
	l.spot_attenuation = 1.2
	l.shadow_enabled = shadow
	l.shadow_bias = 0.03
	add_child(l)
	l.look_at_from_position(pos, Vector3(0, 1.0, 0))
	return l


func _apply_quality() -> void:
	_env.glow_enabled = Settings.detail("glow")
	_probe.visible = int(Settings.get_value("reflections")) > 0
	for b in _beams:
		b.visible = int(Settings.get_value("particles")) > 0 and not Settings.get_value("reduced_effects")
	for m in _towers:
		m.visible_instance_count = -1 if int(Settings.get_value("view_distance")) > 0 else int(m.instance_count * 0.55)
	_key.shadow_enabled = int(Settings.get_value("shadows")) > 0


func _build_city() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var lists := [[], [], [], []]
	for i in 118:
		var a := rng.randf_range(-1.35, 1.35) + PI
		var d := rng.randf_range(135, 380)
		var s := rng.randf_range(0.75, 1.55) * (1.0 + d / 420.0)
		var p := Vector3(sin(a) * d, -44.0, cos(a) * d)
		if absf(p.x) < 26.0 and d < 230.0:
			continue
		lists[rng.randi() % 4].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.8, 1.35), s)), p))
	for i in 4:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = MaterialLibrary.mesh("city_tower_%d" % i)
		mm.instance_count = lists[i].size()
		_towers.append(mm)
		for j in lists[i].size():
			mm.set_instance_transform(j, lists[i][j])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	var spire := MaterialLibrary.instance("vine_spire")
	spire.position = Vector3(-46, -40, -150)
	spire.scale = Vector3.ONE * 3.2
	add_child(spire)
	for i in 3:
		var r := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 9.6 + i * 2.6
		tm.outer_radius = tm.inner_radius + 0.22
		tm.rings = 64
		tm.ring_segments = 8
		tm.material = MaterialLibrary.material("glow_green" if i != 1 else "glow_cyan")
		r.mesh = tm
		r.position = Vector3(-46, 14 + i * 1.5, -150)
		r.rotation = Vector3(0.3 * i, 0, 0.35 - 0.2 * i)
		add_child(r)
		_rings.append(r)
	_build_adverts()
	var car := MaterialLibrary.mesh("hover_car")
	for i in 22:
		var c := MeshInstance3D.new()
		c.mesh = car
		c.scale = Vector3.ONE * rng.randf_range(0.7, 1.3)
		add_child(c)
		var dirn := 1.0 if i % 2 else -1.0
		_cars.append([c, rng.randf_range(-30, -110), rng.randf_range(-5, 15), dirn, rng.randf_range(9, 24), rng.randf_range(-130, 130)])


## Light rings on the platform plus a probe, so metal and visors mirror the rooftop.
func _build_platform_fx() -> void:
	_fx.shader = load("res://environments/shaders/platform_fx.gdshader")
	var q := PlaneMesh.new()
	q.size = Vector2(6.4, 6.4)
	q.material = _fx
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.position.y = 0.02
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_probe.size = Vector3(30, 16, 30)
	_probe.position = Vector3(0, 3, 0)
	_probe.origin_offset = Vector3(0, -1.6, 1.6)
	_probe.intensity = 1.1
	_probe.max_distance = 260.0
	_probe.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
	_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	add_child(_probe)


## Floating holographic boards and searchlights over the city. All brands are invented.
func _build_adverts() -> void:
	var wide := MaterialLibrary.material("holo_b")
	for b: Array in [[Vector3(-46, 21, -118), 0.42, 26.0], [Vector3(38, 27, -104), -0.36, 24.0], [Vector3(6, 40, -160), 0.0, 34.0], [Vector3(-78, 8, -140), 0.55, 24.0], [Vector3(76, 6, -132), -0.55, 26.0]]:
		var q := QuadMesh.new()
		q.size = Vector2(b[2], float(b[2]) * 0.25)
		q.material = wide
		var m := MeshInstance3D.new()
		m.mesh = q
		m.position = b[0]
		m.rotation.y = b[1]
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.set_meta("y", float((b[0] as Vector3).y))
		add_child(m)
		_boards.append(m)
	for s: Array in [[Vector3(-58, -20, -150), Color(0.35, 1.0, 0.65)], [Vector3(52, -20, -170), Color(0.65, 0.45, 1.0)], [Vector3(14, -22, -210), Color(0.45, 0.8, 1.0)]]:
		var c := CylinderMesh.new()
		c.bottom_radius = 1.2
		c.top_radius = 13.0
		c.height = 150.0
		c.radial_segments = 24
		c.rings = 1
		c.cap_top = false
		c.cap_bottom = false
		var mat := ShaderMaterial.new()
		mat.shader = load("res://environments/shaders/beam.gdshader")
		mat.set_shader_parameter("color", s[1])
		c.material = mat
		var pivot := Node3D.new()
		pivot.position = s[0]
		add_child(pivot)
		var m := MeshInstance3D.new()
		m.mesh = c
		m.position.y = 75.0
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(m)
		_beams.append(pivot)


func _build_motes() -> void:
	var p := GPUParticles3D.new()
	p.amount = 60
	p.lifetime = 8
	p.preprocess = 8
	p.visibility_aabb = AABB(Vector3(-9, -3, -9), Vector3(18, 12, 18))
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(6, 1.8, 5)
	m.gravity = Vector3.ZERO
	m.direction = Vector3.UP
	m.spread = 30
	m.initial_velocity_min = 0.08
	m.initial_velocity_max = 0.35
	m.scale_min = 0.4
	var g := Gradient.new()
	g.set_color(0, Color(0.3, 1, 0.5, 0))
	g.set_color(1, Color(0.3, 1, 0.5, 0))
	g.add_point(0.5, Color(0.4, 1, 0.6, 0.9))
	var gt := GradientTexture1D.new()
	gt.gradient = g
	m.color_ramp = gt
	p.process_material = m
	var q := QuadMesh.new()
	q.size = Vector2(0.06, 0.06)
	q.material = MaterialLibrary.fx("fx_soft")
	p.draw_pass_1 = q
	p.position = Vector3(0, 1.4, 0)
	add_child(p)


## Replaces the hero on the platform at once; the rim light takes the hero's colour.
func show_hero(data: HeroData, animated := true) -> void:
	if visual:
		visual.queue_free()
		hero_root.remove_child(visual)
	visual = HeroVisual.new()
	hero_root.add_child(visual)
	visual.setup(data)
	if data.lobby_clip != "Idle":
		visual.hold_pose(data.lobby_clip)
	for l in _lights:
		l.light_color = data.accent
		l.light_energy = 20.0 * data.lobby_light
	_key.light_energy = 24.0 * data.lobby_light
	for l in _soft:
		l.light_energy = float(l.get_meta("full")) * minf(data.lobby_light * 1.4, 1.0)
	var head := visual.skeleton.find_bone("Head")
	_face_y = visual.skeleton.get_bone_global_rest(head).origin.y * data.model_scale + 0.02
	_fx.set_shader_parameter("color", data.accent.lerp(Color(0.2, 1.0, 0.45), 0.25))
	weapon_view = false
	_idle_in = randf_range(6.0, 9.0)
	_last_idle = -1
	if animated:
		zoom = 0.0
		hero_root.rotation.y = 0.28 - 1.5
		_spin_vel = 0.0
		create_tween().tween_property(hero_root, "rotation:y", 0.28, 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		# entrance: the hero forms out of energy from the feet up
		visual._set_dissolve(1.0)
		visual.dissolve(0.0, 0.75)
		create_tween().tween_method(func(v: float) -> void: _fx.set_shader_parameter("power", v), 2.6, 0.6, 1.1)
		play_unique_idle(0)
		_flash_ring(data.accent)


func _flash_ring(color: Color) -> void:
	var r := EnergyRing.new(false)
	add_child(r)
	r.play(Vector3.ZERO, color, 3.2, 0.5)
	get_tree().create_timer(0.7).timeout.connect(r.queue_free)


func rotate_hero(pixels: float) -> void:
	hero_root.rotation.y += pixels * 0.0075
	_spin_vel = pixels * 0.0075 * 60.0


func change_zoom(amount: float) -> void:
	zoom = clampf(zoom + amount, 0.0, 1.0)
	weapon_view = false


## Double tap: back to the front view.
func reset_view() -> void:
	zoom = 0.0
	weapon_view = false
	_spin_vel = 0.0
	var to := hero_root.rotation.y - angle_difference(0.28, hero_root.rotation.y)
	create_tween().tween_property(hero_root, "rotation:y", to, 0.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## Close view of the hero's weapon, held up and turned to the light.
func show_weapon(on: bool) -> void:
	weapon_view = on
	zoom = 0.0
	if on:
		visual.fire("emote", {"orbs": "PowerUp", "bow": "BowDraw", "blades": "Deflect"}.get(visual.hero.weapon, "Interact"), 0.7)
		visual.set_energy(1.0)
	else:
		reset_view()


func play_unique_idle(forced := -1) -> void:
	var list := visual.hero.emotes
	var i := forced if forced >= 0 else randi() % list.size()
	if i == _last_idle and forced < 0:
		i = (i + 1) % list.size()
	_last_idle = i
	visual.fire("emote", list[i], 1.0)
	visual.face.express({"Smile": 0.8, "BrowUp": 0.3} if randf() < 0.6 else {"Smirk": 0.9}, 1.8)


func _process(delta: float) -> void:
	_t += delta
	if not touching:
		_spin_vel = lerpf(_spin_vel, 0.0, 1.0 - exp(-4.0 * delta))
		hero_root.rotation.y += _spin_vel * delta
	_idle_in -= delta
	if _idle_in <= 0.0:
		_idle_in = randf_range(9.0, 15.0)
		play_unique_idle()
	# slow weight shift from foot to foot, layered over the breathing idle clip
	visual.locomotion(Vector2.ZERO, false, 0.0, delta)
	visual.pose.lower_yaw = sin(_t * 0.55) * 0.09
	_meet_eyes(delta)
	for b in _boards:
		b.position.y = float(b.get_meta("y")) + sin(_t * 0.4 + b.position.x) * 0.8
	for i in _beams.size():
		_beams[i].rotation = Vector3(sin(_t * 0.13 + i * 2.0) * 0.22, 0, cos(_t * 0.11 + i) * 0.30)
	visual.position.x = sin(_t * 0.55) * 0.012
	for i in _rings.size():
		_rings[i].rotate_object_local(Vector3.UP, delta * 0.2)
		_rings[i].rotation.x = 0.25 * sin(_t * 0.3 + i)
	for c: Array in _cars:
		c[5] += c[3] * c[4] * delta
		if absf(c[5]) > 135.0:
			c[5] = -135.0 * c[3]
		(c[0] as Node3D).position = Vector3(c[5], c[2] + sin(_t * 0.6 + c[1]) * 0.5, c[1])
		(c[0] as Node3D).rotation.y = PI / 2 * c[3]
	_update_camera(delta)


## The hero keeps looking at the player while the head can still turn that far.
func _meet_eyes(delta: float) -> void:
	var yaw := angle_difference(0.0, -hero_root.rotation.y)
	var pull := clampf(1.6 - absf(yaw) * 0.9, 0.0, 1.0)
	var want := Vector2(clampf(yaw, -1.0, 1.0) * 0.62 * pull, 0.0)
	visual.pose.look = visual.pose.look.lerp(want, 1.0 - exp(-5.0 * delta))
	visual.face.focus = Vector2(clampf(yaw * 0.5, -0.6, 0.6) * pull, 0.0)
	_smile_in -= delta
	if _smile_in <= 0.0:
		_smile_in = randf_range(5.0, 9.0)
		visual.face.express([{"Smile": 0.45}, {"Smirk": 0.6}, {"BrowUp": 0.6}][randi() % 3], 2.2)


func _update_camera(delta: float) -> void:
	var k := 1.0 - exp(-7.0 * delta) if delta > 0.0 else 1.0
	_zoom_now = lerpf(_zoom_now, zoom, k)
	_framing_now = lerpf(_framing_now, framing, k)
	_inspect_now = lerpf(_inspect_now, 1.0 if inspecting else 0.0, k)
	var dist := lerpf(lerpf(4.7, 3.9, _inspect_now), 1.35, _zoom_now)
	var y := lerpf(0.98, _face_y, _zoom_now)
	_weapon_now = lerpf(_weapon_now, 1.0 if weapon_view else 0.0, k)
	dist = lerpf(dist, 1.9, _weapon_now)
	y = lerpf(y, 1.18, _weapon_now)
	var sway := Vector3(sin(_t * 0.23) * 0.09, sin(_t * 0.31) * 0.035, 0) * (1.0 - _inspect_now)
	camera.position = Vector3(0, y + lerpf(0.10, 0.0, _zoom_now), dist) + sway
	camera.position.x += _weapon_now * 0.85
	camera.look_at(Vector3(0, y, 0))
	camera.h_offset = _framing_now * lerpf(1.05, 0.36, _zoom_now) * (-1.0 if Localization.is_rtl() else 1.0)


## Tap, double tap, swipe and pinch on the stage, shared by the lobby and the hero menu.
class Gestures:
	var stage: LobbyStage
	var _fingers := {}
	var _moved := 0.0
	var _down := 0
	var _last_tap := -1000
	var _tap_id := 0

	func _init(s: LobbyStage) -> void:
		stage = s

	func handle(e: InputEvent) -> void:
		if e is InputEventScreenTouch:
			if e.pressed:
				if _fingers.is_empty():
					_moved = 0.0
					_down = Time.get_ticks_msec()
				else:
					_moved = 999.0
				_fingers[e.index] = e.position
			else:
				_fingers.erase(e.index)
				if _fingers.is_empty() and _moved < 14.0 and Time.get_ticks_msec() - _down < 350:
					_tap()
			stage.touching = not _fingers.is_empty()
		elif e is InputEventScreenDrag:
			_moved += e.relative.length()
			if _fingers.size() >= 2:
				for i: int in _fingers:
					if i != e.index:
						var other: Vector2 = _fingers[i]
						var before: float = (_fingers.get(e.index, e.position) as Vector2).distance_to(other)
						stage.change_zoom((e.position.distance_to(other) - before) * 0.0032)
						break
			else:
				stage.rotate_hero(e.relative.x)
			_fingers[e.index] = e.position
		elif e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			stage.change_zoom(0.12 if e.button_index == MOUSE_BUTTON_WHEEL_UP else -0.12)

	func _tap() -> void:
		var now := Time.get_ticks_msec()
		_tap_id += 1
		if now - _last_tap < 320:
			_last_tap = -1000
			stage.reset_view()
			return
		_last_tap = now
		# wait a moment: a second tap means "reset", not "move"
		var id := _tap_id
		await stage.get_tree().create_timer(0.33).timeout
		if id == _tap_id and is_instance_valid(stage) and not stage.weapon_view:
			stage.play_unique_idle()
