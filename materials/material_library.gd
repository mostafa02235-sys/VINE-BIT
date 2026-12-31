class_name MaterialLibrary
## One shared material per surface name, so the whole world batches on a small material set.

const T := "res://textures/env/"
static var _cache := {}


static func material(n: String) -> Material:
	if _cache.has(n):
		return _cache[n]
	var m := _create(n)
	m.resource_name = n
	_cache[n] = m
	return m


static func _std(tex: String, color: Color, rough := 0.8, metal := 0.0, normal := "", depth := 0.8) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	if tex != "":
		m.albedo_texture = load(T + tex + ".png")
	m.roughness = rough
	m.metallic = metal
	m.metallic_specular = 0.4
	if normal != "":
		m.normal_enabled = true
		m.normal_texture = load(T + normal + ".png")
		m.normal_scale = depth
	return m


## Breaks up uniform shine with a tiling roughness map.
static func _rough(m: StandardMaterial3D) -> StandardMaterial3D:
	m.roughness_texture = load(T + "rough_var.png")
	m.roughness = minf(m.roughness * 1.45, 1.0)
	return m


static func _glow(c: Color, e := 2.2) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(c.r * 0.35, c.g * 0.35, c.b * 0.35)
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = e
	return m


static func _shader(file: String, params := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://environments/shaders/%s.gdshader" % file)
	for k: String in params:
		m.set_shader_parameter(k, params[k])
	return m


static func _create(n: String) -> Material:
	match n:
		"panel": return _rough(_std("panel_albedo", Color(0.84, 0.88, 0.91), 0.75, 0.05, "panel_normal"))
		"panel_dark": return _rough(_std("panel_albedo", Color(0.17, 0.20, 0.25), 0.72, 0.35, "panel_normal"))
		"tech":
			var t := _rough(_std("tech_albedo", Color(0.30, 0.34, 0.40), 0.7, 0.55, "tech_normal"))
			t.emission_enabled = true
			t.emission = Color(0.12, 1.0, 0.42)
			t.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
			t.emission_texture = load(T + "tech_emission.png")
			t.emission_energy_multiplier = 1.5
			return t
		"wood": return _std("wood_albedo", Color.WHITE, 0.82, 0.0, "wood_normal", 0.9)
		"solar": return _std("solar", Color.WHITE, 0.18, 0.35)
		"sign":
			var s := _std("sign", Color.WHITE, 0.4)
			s.emission_enabled = true
			s.emission_texture = load(T + "sign.png")
			s.emission_energy_multiplier = 0.55
			return s
		"holo_a", "holo_b": return _shader("holo", {"ads": load(T + "holo.png"), "wide": 1.0 if n == "holo_b" else 0.0})
		"needles": return _shader("foliage", {"albedo_tex": load(T + "needles.png"), "noise_tex": load(T + "noise.png"), "tone_a": Color(0.75, 1.0, 0.9), "tone_b": Color(1.1, 1.1, 0.8), "wind": 0.6})
		"flora": return _shader("flora", {"albedo_tex": load(T + "flora.png")})
		"concrete": return _rough(_std("concrete_albedo", Color(0.84, 0.85, 0.84), 1.0, 0.0, "concrete_normal", 0.7))
		"metal_dark": return _rough(_std("metal_albedo", Color(0.24, 0.26, 0.30), 0.62, 0.8, "metal_normal", 0.5))
		"metal_grate": return _std("panel_albedo", Color(0.34, 0.37, 0.41), 0.5, 0.5, "metal_normal")
		"accent": return _std("panel_albedo", Color(0.07, 0.50, 0.27), 0.45, 0.1)
		"crate": return _std("metal_albedo", Color(0.36, 0.42, 0.46), 0.6, 0.2, "metal_normal")
		"dirt": return _std("dirt_albedo", Color.WHITE, 1.0)
		"rock": return _std("rock_albedo", Color(0.95, 0.95, 0.97), 0.92, 0.0, "rock_normal", 1.0)
		"bark": return _std("bark_albedo", Color.WHITE, 1.0)
		"vine": return _std("bark_albedo", Color(0.30, 0.72, 0.32), 0.7)
		"container":
			var m := _std("metal_albedo", Color.WHITE, 0.6, 0.1)
			m.vertex_color_use_as_albedo = true
			m.vertex_color_is_srgb = true
			m.cull_mode = BaseMaterial3D.CULL_DISABLED # open containers are seen from inside
			return m
		"glass":
			var g := _std("", Color(0.30, 0.62, 0.68, 0.34), 0.08, 0.3)
			g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			return g
		"glow_green": return _glow(Color(0.03, 1.0, 0.26), 1.15)
		"glow_white": return _glow(Color(0.92, 1.0, 0.95), 1.8)
		"glow_orange": return _glow(Color(1.0, 0.42, 0.06), 2.0)
		"glow_cyan": return _glow(Color(0.10, 0.65, 1.0), 1.4)
		"glow_red": return _glow(Color(1.0, 0.12, 0.08))
		"facade":
			var f := _std("facade_albedo", Color.WHITE, 0.4, 0.3)
			f.emission_enabled = true
			f.emission_texture = load(T + "facade_emission.png")
			f.emission_energy_multiplier = 1.15
			f.emission_operator = BaseMaterial3D.EMISSION_OP_ADD
			f.emission = Color.BLACK
			return f
		"leaves": return _shader("foliage", {"albedo_tex": load(T + "leaves.png"), "noise_tex": load(T + "noise.png")})
		"grass": return _shader("grass", {"albedo_tex": load(T + "grass_blades.png")})
		"water": return _shader("water", {"noise_tex": load(T + "noise.png")})
		"fence": return _shader("energy_fence")
		"orb": return _shader("orb")
	push_warning("Unknown material: " + n)
	return _std("", Color.MAGENTA)


static var _meshes := {}


## Loads a kit model and returns its mesh with library materials assigned.
static func mesh(model: String) -> Mesh:
	if _meshes.has(model):
		return _meshes[model]
	var root: Node = (load("res://environments/models/%s.glb" % model) as PackedScene).instantiate()
	var mi: MeshInstance3D = root.find_children("*", "MeshInstance3D", true, false)[0]
	var m := mi.mesh
	for i in m.get_surface_count():
		var src := m.surface_get_material(i)
		m.surface_set_material(i, material(src.resource_name if src else ""))
	root.free()
	_meshes[model] = m
	return m


static func instance(model: String) -> MeshInstance3D:
	var i := MeshInstance3D.new()
	i.name = model.to_pascal_case()
	i.mesh = mesh(model)
	return i


## Emissive material in any colour (energy weapons, projectiles).
static func glow(c: Color, energy := 2.0) -> StandardMaterial3D:
	var key := "glow:%s:%s" % [c, energy]
	if not _cache.has(key):
		_cache[key] = _glow(c, energy)
	return _cache[key]


## Unshaded, vertex-coloured, transparent – tails, blade waves, ribbons.
static func vertex_glow() -> StandardMaterial3D:
	if not _cache.has("vertex_glow"):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.vertex_color_use_as_albedo = true
		m.disable_fog = true
		_cache["vertex_glow"] = m
	return _cache["vertex_glow"]


## Additive billboard material for particles and flashes.
static func fx(tex: String, color := Color.WHITE, particles := true, additive := true) -> StandardMaterial3D:
	var key := "fx:%s:%s:%s:%s" % [tex, color, particles, additive]
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if additive else BaseMaterial3D.BLEND_MODE_MIX
	m.albedo_texture = load(T + tex + ".png")
	m.albedo_color = color
	m.vertex_color_use_as_albedo = particles
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES if particles else BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.disable_fog = true
	_cache[key] = m
	return m
