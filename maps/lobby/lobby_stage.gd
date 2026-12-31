class_name LobbyStage
extends Node3D
## The 3D half of the lobby: hero on the platform, animated city, traffic, lights and camera.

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


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_build_environment()
	add_child(MaterialLibrary.instance("lobby_platform"))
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
	_env.ambient_light_color = Color(0.36, 0.60, 0.58)
	_env.ambient_light_energy = 0.55
	_env.tonemap_mode = Environment.TONE_MAPPER_ACES
	_env.fog_enabled = true
	_env.fog_light_color = Color(0.035, 0.20, 0.16)
	_env.fog_density = 0.0062
	_env.fog_sky_affect = 0.0
	_env.glow_intensity = 0.7
	_env.glow_bloom = 0.04
	_env.glow_hdr_threshold = 1.0
	_env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	var we := WorldEnvironment.new()
	we.environment = _env
	add_child(we)
	_key = _spot(Vector3(2.6, 4.6, 4.2), Color(1.0, 0.95, 0.88), 24.0, true)
	_spot(Vector3(-3.6, 3.0, -3.0), Color(0.22, 1.0, 0.50), 24.0)
	_lights = [_spot(Vector3(3.8, 2.4, -2.8), Color(1.0, 0.25, 0.12), 20.0)]
	_spot(Vector3(-3.2, 1.6, 3.6), Color(0.55, 0.85, 1.0), 7.0)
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
	_env.glow_enabled = int(Settings.get_value("quality")) > 0
	_key.shadow_enabled = int(Settings.get_value("shadows")) > 0


func _build_city() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var lists := [[], [], [], []]
	for i in 92:
		var a := rng.randf_range(-1.35, 1.35) + PI
		var d := rng.randf_range(105, 300)
		var s := rng.randf_range(0.75, 1.55) * (1.0 + d / 420.0)
		var p := Vector3(sin(a) * d, -26.0, cos(a) * d)
		if absf(p.x) < 20.0 and d < 170.0:
			continue
		lists[rng.randi() % 4].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.8, 1.35), s)), p))
	for i in 4:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = MaterialLibrary.mesh("city_tower_%d" % i)
		mm.instance_count = lists[i].size()
		for j in lists[i].size():
			mm.set_instance_transform(j, lists[i][j])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	var spire := MaterialLibrary.instance("vine_spire")
	spire.position = Vector3(-30, -26, -100)
	spire.scale = Vector3.ONE * 2.6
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
		r.position = Vector3(-30, 17 + i * 1.5, -100)
		r.rotation = Vector3(0.3 * i, 0, 0.35 - 0.2 * i)
		add_child(r)
		_rings.append(r)
	var car := MaterialLibrary.mesh("hover_car")
	for i in 16:
		var c := MeshInstance3D.new()
		c.mesh = car
		c.scale = Vector3.ONE * rng.randf_range(0.7, 1.3)
		add_child(c)
		var dirn := 1.0 if i % 2 else -1.0
		_cars.append([c, rng.randf_range(-30, -110), rng.randf_range(-5, 15), dirn, rng.randf_range(9, 24), rng.randf_range(-130, 130)])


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
	_idle_in = randf_range(6.0, 9.0)
	_last_idle = -1
	if animated:
		zoom = 0.0
		hero_root.rotation.y = 0.28 - 1.5
		_spin_vel = 0.0
		create_tween().tween_property(hero_root, "rotation:y", 0.28, 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		visual.scale = Vector3.ONE * 0.86
		create_tween().tween_property(visual, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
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


func play_unique_idle(forced := -1) -> void:
	var list := visual.hero.emotes
	var i := forced if forced >= 0 else randi() % list.size()
	if i == _last_idle and forced < 0:
		i = (i + 1) % list.size()
	_last_idle = i
	visual.fire("emote", list[i], 1.0)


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


func _update_camera(delta: float) -> void:
	var k := 1.0 - exp(-7.0 * delta) if delta > 0.0 else 1.0
	_zoom_now = lerpf(_zoom_now, zoom, k)
	_framing_now = lerpf(_framing_now, framing, k)
	_inspect_now = lerpf(_inspect_now, 1.0 if inspecting else 0.0, k)
	var dist := lerpf(lerpf(4.7, 3.9, _inspect_now), 1.35, _zoom_now)
	var y := lerpf(0.98, 1.60, _zoom_now)
	var sway := Vector3(sin(_t * 0.23) * 0.09, sin(_t * 0.31) * 0.035, 0) * (1.0 - _inspect_now)
	camera.position = Vector3(0, y + lerpf(0.10, 0.0, _zoom_now), dist) + sway
	camera.look_at(Vector3(0, y, 0))
	camera.h_offset = _framing_now * lerpf(1.05, 0.36, _zoom_now)
