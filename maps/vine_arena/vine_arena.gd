extends Node3D
## VINE ARENA (300 x 300 m training map). Builds terrain, buildings, props, targets and spawns
## from layout.json, spreading the work over frames so the loading bar stays honest.

const DIR := "res://maps/vine_arena/"
const CELL := 60.0
const EDGE := 141.0
## What props are made of, for impact effects.
const SURFACES := {
	"container": "metal", "container_open": "metal", "crate": "metal", "street_lamp": "metal", "fence_post": "metal",
	"barrel": "metal", "pipe_stack": "metal", "power_unit": "metal", "terminal": "metal", "holo_board": "metal",
	"sign_post": "metal", "bollard": "metal", "drill_rig": "metal", "grapple_tower_a": "metal", "grapple_tower_b": "metal",
	"tree_a": "dirt", "tree_b": "dirt", "tree_c": "dirt", "tree_pine": "dirt", "bush": "grass", "bench": "dirt", "bridge": "dirt",
}
## Share of the prop distance at which small things stop being drawn. Tall things always stay.
const CULL := {
	"kerb": 0.6, "bollard": 0.6, "barrel": 0.7, "bench": 0.7, "terminal": 0.7, "sign_post": 0.7, "bush": 0.8, "rock_c": 0.7,
	"planter_box": 0.8, "drill_rig": 0.8, "pipe_stack": 0.8, "crate": 1.0, "barrier": 1.0, "cover_wall": 1.0, "rock_a": 1.0,
	"street_lamp": 1.0, "holo_board": 1.0, "power_unit": 1.0,
}

var layout: Dictionary
var player: Player
var hud: GameHud
var training: TrainingGround
var game: MatchGame ## PLAY VS BOTS; null in training
var eliminations := 0
var _heights := PackedFloat32Array()
var _n := 0
var _size := 300.0
var _built := false
var _progress := 0.0
var _light: DayLight
var _ground_mat: ShaderMaterial
var _water_mat: ShaderMaterial
var _splat: Image
var _flora: Array[MultiMeshInstance3D] = []
var _lamps: Array[OmniLight3D] = []
var _probe: ReflectionProbe
var _grass: Array[MultiMeshInstance3D] = []
var _props: Array[MultiMeshInstance3D] = []
var _grass_mat: ShaderMaterial
var _shapes := {}
var _shock := 0.0


func is_built() -> bool: return _built
func build_progress() -> float: return _progress


func _ready() -> void:
	Sfx.pad(false)
	Combat.reset_rules()
	layout = JSON.parse_string(FileAccess.get_file_as_string(DIR + "layout.json"))
	_n = int(layout.n)
	_size = layout.size
	_heights.resize(_n * _n)
	for i in _heights.size():
		_heights[i] = layout.heights[i]
	_light = DayLight.new()
	add_child(_light)
	_splat = (load(DIR + "splat.png") as Texture2D).get_image()
	if _splat.is_compressed():
		_splat.decompress()
	await _step(0.1)
	await _build_terrain()
	await _step(0.4)
	for b: Array in layout.buildings:
		_add_building(b)
		await _step(_progress + 0.03)
	_build_props()
	await _step(0.75)
	await _build_grass()
	_build_boundary()
	_build_flora()
	_build_lights()
	_build_water()
	var fx := Effects.new()
	add_child(fx)
	fx.water = AABB(Vector3(layout.pond[0] - 33.0, layout.pond[1] - 6.0, layout.pond[2] - 28.0), Vector3(66, 6, 56))
	fx.ground_kind = ground_kind
	if GameState.match_config:
		await _start_match(GameState.match_config)
	else:
		_spawn_targets()
		_spawn_player()
		await _step(0.97)
		training = TrainingGround.new()
		training.setup(self, player, hud)
		add_child(training)
	_apply_quality()
	apply_time()
	Settings.changed.connect(func(k: String) -> void:
		if k == "time_of_day":
			apply_time()
		elif k in ["shadows", "vegetation", "view_distance", "bloom", "reduced_effects", "reflections", "water"]:
			_apply_quality())
	_progress = 1.0
	_built = true


func _step(p: float) -> void:
	_progress = p
	await get_tree().process_frame


# ---------------------------------------------------------------- environment
## Sunrise, day, sunset or night, chosen in the training menu or in the settings.
func apply_time() -> void:
	var p := _light.apply(GameState.match_config.time_of_day if GameState.match_config else Settings.get_value("time_of_day"))
	_ground_mat.set_shader_parameter("cloud_shade", p.shade)
	for k in ["shallow", "deep", "sky_tint"]:
		_water_mat.set_shader_parameter(k, p[k])
	for l in _lamps:
		l.visible = p.lamps > 0.0 or l.has_meta("indoor")
		l.light_energy = float(l.get_meta("indoor")) if l.has_meta("indoor") else 3.0 * float(p.lamps)
	if _probe:
		# one capture per change of light is enough: nothing big moves
		_probe.update_mode = ReflectionProbe.UPDATE_ALWAYS
		await get_tree().process_frame
		await get_tree().process_frame
		_probe.update_mode = ReflectionProbe.UPDATE_ONCE


func _apply_quality() -> void:
	_light.apply_quality()
	var far: float = Settings.detail("far")
	if player:
		player.rig.camera.far = far
	var dist: float = Settings.detail("grass_dist")
	_grass_mat.set_shader_parameter("fade_end", maxf(dist, 1.0))
	for g in _grass:
		g.visible = dist > 0.0
		g.visibility_range_end = dist + 15.0
		g.multimesh.visible_instance_count = int(g.multimesh.instance_count * float(Settings.detail("grass")))
	(MaterialLibrary.material("flora") as ShaderMaterial).set_shader_parameter("fade_end", maxf(dist * 1.2, 1.0))
	for g in _flora:
		g.visible = dist > 0.0
		g.visibility_range_end = dist * 1.2 + 28.0
		g.multimesh.visible_instance_count = int(g.multimesh.instance_count * float(Settings.detail("grass")))
	for p in _props:
		var d: float = Settings.detail("prop_dist") * float(p.get_meta("cullable", 0.0))
		p.visibility_range_end = d + CELL * 0.5 if d > 0.0 else 0.0
	_ground_mat.set_shader_parameter("detail", int(Settings.get_value("vegetation")) > 0)
	_water_mat.set_shader_parameter("quality", [0.0, 0.7, 1.0][int(Settings.get_value("water"))])
	_probe.visible = int(Settings.get_value("reflections")) > 0
	_probe.enable_shadows = false


func _build_lights() -> void:
	_probe = ReflectionProbe.new()
	_probe.size = Vector3(120, 50, 150)
	_probe.position = Vector3(0, 14, -20)
	_probe.origin_offset = Vector3(0, -6, 44)
	_probe.max_distance = 220.0
	_probe.intensity = 0.8
	_probe.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
	_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	_probe.cull_mask = 1
	add_child(_probe)
	for p: Array in layout.props:
		if p[0] == "street_lamp":
			_lamp(Vector3(p[1], p[2] + 4.3, p[3]), Color(0.80, 1.0, 0.88), 15.0)
	# rooms stay readable at any hour
	for l: Array in [[-7.0, 5.4, -58.0], [7.0, 5.4, -58.0], [0.0, 9.6, -58.0], [-72.0, 7.4, -13.0], [-72.0, 7.4, 1.0], [30.0, 3.9, 64.0]]:
		_lamp(Vector3(l[0], l[1], l[2]), Color(0.92, 1.0, 0.94), 13.0, 1.5)


func _lamp(at: Vector3, color: Color, reach: float, indoor := 0.0) -> void:
	var l := OmniLight3D.new()
	l.position = at
	l.light_color = color
	l.omni_range = reach
	l.omni_attenuation = 1.2
	l.light_specular = 0.3
	l.distance_fade_enabled = true
	l.distance_fade_begin = 45.0
	l.distance_fade_length = 15.0
	if indoor > 0.0:
		l.set_meta("indoor", indoor)
	_lamps.append(l)
	add_child(l)


# ---------------------------------------------------------------- terrain
func height_at(x: float, z: float) -> float:
	var s := _size / (_n - 1)
	var fx := clampf((x + _size * 0.5) / s, 0.0, _n - 1.001)
	var fz := clampf((z + _size * 0.5) / s, 0.0, _n - 1.001)
	var i := int(fx)
	var j := int(fz)
	var u := fx - i
	var v := fz - j
	var a := _heights[j * _n + i]
	var b := _heights[j * _n + i + 1]
	var c := _heights[(j + 1) * _n + i]
	var d := _heights[(j + 1) * _n + i + 1]
	# matches the triangle split used by the mesh
	return a + (b - a) * u + (c - a) * v if u + v <= 1.0 else d + (c - d) * (1.0 - u) + (b - d) * (1.0 - v)


func _normal(i: int, j: int) -> Vector3:
	var s := _size / (_n - 1)
	var l := _heights[j * _n + maxi(i - 1, 0)]
	var r := _heights[j * _n + mini(i + 1, _n - 1)]
	var u := _heights[maxi(j - 1, 0) * _n + i]
	var d := _heights[mini(j + 1, _n - 1) * _n + i]
	return Vector3(l - r, 2.0 * s, u - d).normalized()


func _build_terrain() -> void:
	var mat := ShaderMaterial.new()
	_ground_mat = mat
	mat.shader = load("res://environments/shaders/terrain.gdshader")
	for t: Array in [["grass", "grass"], ["rock", "rock"], ["road", "asphalt"], ["pave", "concrete"]]:
		mat.set_shader_parameter(t[0] + "_nrm", load("res://textures/env/%s_normal.png" % t[1]))
	mat.set_shader_parameter("pave_tex", load("res://textures/env/concrete_albedo.png"))
	mat.set_shader_parameter("water_level", float(layout.pond[1]))
	for t in ["grass", "dirt", "rock"]:
		mat.set_shader_parameter(t + "_tex", load("res://textures/env/%s_albedo.png" % t))
	mat.set_shader_parameter("road_tex", load("res://textures/env/asphalt_albedo.png"))
	mat.set_shader_parameter("noise_tex", load("res://textures/env/noise.png"))
	mat.set_shader_parameter("splat_tex", load(DIR + "splat.png"))
	mat.set_shader_parameter("map_size", _size)
	var body := StaticBody3D.new()
	body.name = "Terrain"
	body.set_meta("surface", "ground")
	add_child(body)
	const C := 25
	var s := _size / (_n - 1)
	for cj in range(0, _n - 1, C):
		for ci in range(0, _n - 1, C):
			var verts := PackedVector3Array()
			var norms := PackedVector3Array()
			var idx := PackedInt32Array()
			var w := mini(C, _n - 1 - ci) + 1
			var h := mini(C, _n - 1 - cj) + 1
			for j in h:
				for i in w:
					verts.append(Vector3((ci + i) * s - _size * 0.5, _heights[(cj + j) * _n + ci + i], (cj + j) * s - _size * 0.5))
					norms.append(_normal(ci + i, cj + j))
			for j in h - 1:
				for i in w - 1:
					var a := j * w + i
					idx.append_array([a, a + 1, a + w, a + 1, a + w + 1, a + w])
			var arr := []
			arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX] = verts
			arr[Mesh.ARRAY_NORMAL] = norms
			arr[Mesh.ARRAY_INDEX] = idx
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			mesh.surface_set_material(0, mat)
			var mi := MeshInstance3D.new()
			mi.mesh = mesh
			body.add_child(mi)
			var cs := CollisionShape3D.new()
			cs.shape = mesh.create_trimesh_shape()
			body.add_child(cs)
		await _step(_progress + 0.045)


# ---------------------------------------------------------------- buildings and props
func _box_shape(size: Vector3) -> BoxShape3D:
	if not _shapes.has(size):
		var b := BoxShape3D.new()
		b.size = size
		_shapes[size] = b
	return _shapes[size]


func _add_colliders(body: StaticBody3D, model: String, k := 1.0) -> void:
	for c: Array in layout.colliders.get(model, []):
		var cs := CollisionShape3D.new()
		cs.shape = _box_shape(Vector3(c[3], c[4], c[5]) * k)
		cs.position = Vector3(c[0], c[1], c[2]) * k
		cs.rotation_degrees = Vector3(c[6], c[7], c[8])
		body.add_child(cs)


func _add_building(b: Array) -> void:
	var body := StaticBody3D.new()
	body.name = String(b[0]).to_pascal_case()
	body.position = Vector3(b[1], b[2], b[3])
	body.rotation_degrees.y = b[4]
	body.set_meta("surface", "metal" if b[0] in ["hangar", "sky_deck"] else "concrete")
	add_child(body)
	body.add_child(MaterialLibrary.instance(b[0]))
	_add_colliders(body, b[0])


func _build_props() -> void:
	var cells := {}
	for p: Array in layout.props:
		var t := Transform3D(Basis(Vector3.UP, deg_to_rad(p[4])).scaled(Vector3.ONE * float(p[5])), Vector3(p[1], p[2], p[3]))
		var key := [p[0], floori(p[1] / CELL), floori(p[3] / CELL)]
		if not cells.has(key):
			cells[key] = []
		cells[key].append([t, Color.html(p[6]) if p[6] != "" else Color.WHITE])
		if layout.colliders.get(p[0], []).size() > 0:
			var body := StaticBody3D.new()
			body.position = t.origin
			body.rotation_degrees.y = p[4]
			body.set_meta("surface", SURFACES.get(p[0], "concrete"))
			add_child(body)
			_add_colliders(body, p[0], p[5])
	for key: Array in cells:
		var list: Array = cells[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = String(key[0]).begins_with("container")
		mm.mesh = MaterialLibrary.mesh(key[0])
		mm.instance_count = list.size()
		var center := Vector3((key[1] + 0.5) * CELL, 0, (key[2] + 0.5) * CELL)
		for i in list.size():
			var t: Transform3D = list[i][0]
			t.origin -= center
			mm.set_instance_transform(i, t)
			if mm.use_colors:
				mm.set_instance_color(i, list[i][1])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.position = center
		if CULL.has(key[0]):
			mi.set_meta("cullable", CULL[key[0]])
			mi.visibility_range_end_margin = 6.0
		add_child(mi)
		_props.append(mi)


func _build_grass() -> void:
	_grass_mat = MaterialLibrary.material("grass")
	var mesh := _grass_mesh()
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	const G := 20.0
	const PER := 230
	var blocks := _footprints()
	var row := 0
	for gz in range(-7, 7):
		for gx in range(-7, 7):
			var list: Array[Transform3D] = []
			for i in PER:
				var x := (gx + rng.randf()) * G
				var z := (gz + rng.randf()) * G
				var c := _splat_at(x, z)
				if c.r > 0.1 or c.g > 0.45 or c.a > 0.1:
					continue
				var blocked := false
				for r in blocks:
					if r.has_point(Vector2(x, z)):
						blocked = true
						break
				if blocked:
					continue
				var y := height_at(x, z)
				if absf(height_at(x + 0.6, z) - y) > 0.42 or absf(height_at(x, z + 0.6) - y) > 0.42 or y < -2.2:
					continue
				var sc := rng.randf_range(0.7, 1.3)
				list.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc * rng.randf_range(0.7, 1.15), sc)), Vector3(x - (gx + 0.5) * G, y - 0.04, z - (gz + 0.5) * G)))
			if list.is_empty():
				continue
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = mesh
			mm.instance_count = list.size()
			for i in list.size():
				mm.set_instance_transform(i, list[i])
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			mi.position = Vector3((gx + 0.5) * G, 0, (gz + 0.5) * G)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
			_grass.append(mi)
		row += 1
		await _step(0.75 + 0.2 * row / 14.0)


func _splat_at(x: float, z: float) -> Color:
	var w := _splat.get_width()
	return _splat.get_pixel(clampi(int((x / _size + 0.5) * w), 0, w - 1), clampi(int((z / _size + 0.5) * w), 0, w - 1))


## Ground material under a point, for footsteps and impacts.
func ground_kind(p: Vector3) -> String:
	var c := _splat_at(p.x, p.z)
	if c.r > 0.4 or c.a > 0.4:
		return "concrete"
	return "dirt" if c.g > 0.45 or absf(height_at(p.x + 0.6, p.z) - height_at(p.x, p.z)) > 0.5 else "grass"


func _footprints() -> Array[Rect2]:
	var blocks: Array[Rect2] = []
	for b: Array in layout.buildings:
		var e: Vector2 = {"training_centre": Vector2(16.5, 11.5), "hangar": Vector2(18.2, 13.2), "lab": Vector2(8.2, 7.2), "range": Vector2(13.2, 3.2), "lookout": Vector2(4.2, 4.2)}.get(b[0], Vector2.ZERO)
		blocks.append(Rect2(Vector2(b[1], b[3]) - e, e * 2.0))
	return blocks


## Flowers and ferns in loose patches: one draw call per 60 m cell.
func _build_flora() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for a in 2:
		var d := Vector3(cos(a * PI * 0.5 + 0.4), 0, sin(a * PI * 0.5 + 0.4)) * 0.42
		var p := [-d, d, d + Vector3.UP * 0.84, -d + Vector3.UP * 0.84]
		var uv := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
		for k in [0, 2, 1, 0, 3, 2]:
			st.set_normal(Vector3.UP)
			st.set_uv(uv[k])
			st.add_vertex(p[k])
	st.set_material(MaterialLibrary.material("flora"))
	var mesh := st.commit()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var blocks := _footprints()
	var tones := [Color(1.0, 0.95, 0.9), Color(1.0, 0.75, 0.35), Color(0.95, 0.55, 0.85), Color(0.65, 0.65, 1.0)]
	var cells := {}
	for patch in 190:
		var c := Vector2(rng.randf_range(-128, 128), rng.randf_range(-128, 128))
		var kind := rng.randi_range(0, 3)
		var tone: Color = tones[rng.randi() % 4]
		for i in rng.randi_range(6, 15):
			var q := c + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * 4.5
			var sp := _splat_at(q.x, q.y)
			if sp.r > 0.05 or sp.g > 0.35 or sp.a > 0.05 or blocks.any(func(b: Rect2) -> bool: return b.has_point(q)):
				continue
			var y := height_at(q.x, q.y)
			if y < -2.2 or absf(height_at(q.x + 0.6, q.y) - y) > 0.4:
				continue
			var key := Vector2i(floori(q.x / CELL), floori(q.y / CELL))
			if not cells.has(key):
				cells[key] = []
			cells[key].append([Vector3(q.x, y - 0.03, q.y), kind, tone, rng.randf_range(0.6, 1.15), rng.randf() * TAU])
	for key: Vector2i in cells:
		var list: Array = cells[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = mesh
		mm.instance_count = list.size()
		var mid := Vector3((key.x + 0.5) * CELL, 0, (key.y + 0.5) * CELL)
		for i in list.size():
			var f: Array = list[i]
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, f[4]).scaled(Vector3.ONE * float(f[3])), f[0] - mid))
			mm.set_instance_color(i, f[2])
			mm.set_instance_custom_data(i, Color(f[1], 0, 0, 0))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.position = mid
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_flora.append(mi)


func _grass_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for a in 3:
		var d := Vector3(cos(a * PI / 3.0), 0, sin(a * PI / 3.0)) * 0.52
		var p := [-d, d, d + Vector3.UP * 0.58, -d + Vector3.UP * 0.58]
		var uv := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
		for k in [0, 2, 1, 0, 3, 2]:
			st.set_normal(Vector3.UP)
			st.set_uv(uv[k])
			st.add_vertex(p[k])
	st.set_material(_grass_mat)
	return st.commit()


func _build_boundary() -> void:
	var body := StaticBody3D.new()
	body.name = "Boundary"
	add_child(body)
	for i in 4:
		var along := Vector3(1, 0, 0) if i < 2 else Vector3(0, 0, 1)
		var at := Vector3(0, 0, EDGE + 1.0) if i < 2 else Vector3(EDGE + 1.0, 0, 0)
		if i % 2:
			at = -at
		var cs := CollisionShape3D.new()
		cs.shape = _box_shape(Vector3(286, 80, 1) if i < 2 else Vector3(1, 80, 286))
		cs.position = at + Vector3.UP * 25
		body.add_child(cs)
		var q := QuadMesh.new()
		q.size = Vector2(286, 26)
		q.material = MaterialLibrary.material("fence")
		var mi := MeshInstance3D.new()
		mi.mesh = q
		mi.position = at + Vector3.UP * 9
		mi.rotation.y = 0.0 if along.x > 0 else PI / 2
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)


func _build_water() -> void:
	var p := PlaneMesh.new()
	p.size = Vector2(66, 56)
	p.subdivide_width = 32
	p.subdivide_depth = 28
	_water_mat = MaterialLibrary.material("water")
	p.material = _water_mat
	# depth under the surface, taken from the terrain once: gives colour, foam and soft shores
	var im := Image.create(132, 112, false, Image.FORMAT_L8)
	for j in 112:
		for i in 132:
			var depth := float(layout.pond[1]) - height_at(layout.pond[0] + (i + 0.5) * 0.5 - 33.0, layout.pond[2] + (j + 0.5) * 0.5 - 28.0)
			im.set_pixel(i, j, Color(clampf(depth / 4.0, 0.0, 1.0), 0, 0))
	_water_mat.set_shader_parameter("depth_map", ImageTexture.create_from_image(im))
	_water_mat.set_shader_parameter("area", Vector4(layout.pond[0], layout.pond[2], 66, 56))
	var mi := MeshInstance3D.new()
	mi.mesh = p
	mi.position = Vector3(layout.pond[0], layout.pond[1], layout.pond[2])
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


# ---------------------------------------------------------------- gameplay
func _spawn_targets() -> void:
	for t: Dictionary in layout.targets:
		_add_target(Vector3(t.p[0], t.p[1], t.p[2]), Vector3.INF)
	for m: Dictionary in layout.moving:
		_add_target(Vector3(m.a[0], m.a[1], m.a[2]), Vector3(m.b[0], m.b[1], m.b[2]))


func _add_target(a: Vector3, b: Vector3) -> void:
	var t := TrainingTarget.new()
	t.setup(a, b, height_at)
	t.target_eliminated.connect(_on_target_eliminated)
	add_child(t)


func _on_target_eliminated(t: TrainingTarget) -> void:
	eliminations += 1
	GameState.add_stat("eliminations")
	if t.moving:
		GameState.add_stat("moving_eliminations")
	_reward(15 if t.moving else 10, t.display_name if t.display_name != "Target" else ("Moving target" if t.moving else "Target"))


func on_enemy_eliminated(e: TrainingEnemy) -> void:
	eliminations += 1
	GameState.add_stat("eliminations")
	_reward(25, e.display_name)


func _reward(xp: int, victim: String) -> void:
	GameState.add_xp(xp)
	GameState.bits += 2
	hud.on_elimination(eliminations, victim, xp)


func _start_match(c: MatchConfig) -> void:
	game = MatchGame.new()
	game.setup(c, self)
	add_child(game)
	player = game.player
	await _step(0.94)
	if player:
		hud = GameHud.new()
		add_child(hud)
		hud.setup(player)
		hud.start_match(game)
	await _step(0.98)


func _spawn_player() -> void:
	var s: Array = layout.spawns[0]
	player = Player.new()
	player.name = "Player"
	add_child(player)
	player.setup(HeroRegistry.hero(GameState.hero_id), Transform3D(Basis(), Vector3(s[0], s[1], s[2])))
	hud = GameHud.new()
	add_child(hud)
	hud.setup(player)
	player.eliminated.connect(func() -> void:
		hud.show_eliminated(3.0)
		get_tree().create_timer(3.0, false).timeout.connect(player.respawn))


## The energy fence burns: 60 damage every half second and a push back inside.
func _physics_process(delta: float) -> void:
	if (player == null and game == null) or not _built:
		return
	_shock = maxf(_shock - delta, 0.0)
	if _shock > 0.0:
		return
	for h: Player in (game.heroes if game else [player] as Array[Player]):
		var p := h.global_position
		if maxf(absf(p.x), absf(p.z)) <= EDGE - 0.45 or not h.health.is_alive():
			continue
		_shock = 0.5
		var out := Vector3(signf(p.x), 0, 0) if absf(p.x) > absf(p.z) else Vector3(0, 0, signf(p.z))
		h.health.take_damage(60.0, p + out * 3.0)
		h.velocity += -out * 13.0 + Vector3.UP * 3.0
		Effects.instance.burst(p + out * 0.4 + Vector3.UP, Color(0.2, 1, 0.45), 1.4)
