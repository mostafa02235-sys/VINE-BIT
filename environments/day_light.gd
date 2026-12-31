class_name DayLight
extends Node3D
## Sun, sky, clouds, fog and ambient light of an outdoor map, with four times of day.

## Everything here is tuned by eye against in-engine screenshots; see docs/ART_DIRECTION.md.
const PRESETS := [
	{ # Sunrise
		"angle": Vector3(-14, -118, 0), "sun": Color(1.0, 0.72, 0.50), "energy": 1.35, "ambient": 0.80, "shadow_tone": Color(0.60, 0.58, 0.70), "exposure": 1.0,
		"top": Color(0.20, 0.38, 0.68), "mid": Color(0.62, 0.66, 0.80), "horizon": Color(1.0, 0.76, 0.56), "ground": Color(0.36, 0.34, 0.34),
		"cloud_light": Color(1.0, 0.84, 0.74), "cloud_dark": Color(0.60, 0.54, 0.68), "sun_color": Color(1.0, 0.66, 0.36), "hills": Color(0.46, 0.46, 0.62),
		"clouds": 0.9, "glow": 1.3, "stars": 0.0, "fog": Color(0.86, 0.72, 0.66), "fog_density": 0.0020, "scatter": 0.30, "shade": 0.15, "lamps": 0.4,
		"shallow": Color(0.30, 0.58, 0.58), "deep": Color(0.05, 0.17, 0.26), "sky_tint": Color(1.0, 0.78, 0.62),
	},
	{ # Day
		"angle": Vector3(-46, -132, 0), "sun": Color(1.0, 0.945, 0.84), "energy": 1.60, "ambient": 0.85, "shadow_tone": Color(0.76, 0.78, 0.78), "exposure": 0.95,
		"top": Color(0.10, 0.36, 0.78), "mid": Color(0.42, 0.74, 0.93), "horizon": Color(0.82, 0.93, 0.93), "ground": Color(0.32, 0.42, 0.36),
		"cloud_light": Color(1.0, 0.99, 0.95), "cloud_dark": Color(0.68, 0.78, 0.88), "sun_color": Color(1.0, 0.92, 0.72), "hills": Color(0.42, 0.58, 0.66),
		"clouds": 1.0, "glow": 1.0, "stars": 0.0, "fog": Color(0.68, 0.85, 0.90), "fog_density": 0.0013, "scatter": 0.12, "shade": 0.32, "lamps": 0.0,
		"shallow": Color(0.10, 0.62, 0.58), "deep": Color(0.01, 0.16, 0.24), "sky_tint": Color(0.55, 0.80, 0.92),
	},
	{ # Sunset
		"angle": Vector3(-11, -40, 0), "sun": Color(1.0, 0.56, 0.30), "energy": 1.45, "ambient": 0.85, "shadow_tone": Color(0.60, 0.50, 0.68), "exposure": 1.0,
		"top": Color(0.16, 0.20, 0.48), "mid": Color(0.66, 0.44, 0.60), "horizon": Color(1.0, 0.56, 0.30), "ground": Color(0.30, 0.24, 0.28),
		"cloud_light": Color(1.0, 0.66, 0.46), "cloud_dark": Color(0.44, 0.32, 0.50), "sun_color": Color(1.0, 0.46, 0.16), "hills": Color(0.34, 0.26, 0.44),
		"clouds": 1.0, "glow": 1.5, "stars": 0.0, "fog": Color(0.78, 0.50, 0.46), "fog_density": 0.0020, "scatter": 0.40, "shade": 0.12, "lamps": 0.8,
		"shallow": Color(0.34, 0.42, 0.48), "deep": Color(0.07, 0.10, 0.22), "sky_tint": Color(1.0, 0.60, 0.42),
	},
	{ # Night
		"angle": Vector3(-38, -150, 0), "sun": Color(0.56, 0.72, 1.0), "energy": 1.05, "ambient": 1.35, "shadow_tone": Color(0.34, 0.46, 0.66), "exposure": 1.12,
		"top": Color(0.020, 0.045, 0.12), "mid": Color(0.045, 0.11, 0.21), "horizon": Color(0.10, 0.22, 0.31), "ground": Color(0.04, 0.07, 0.09),
		"cloud_light": Color(0.20, 0.30, 0.42), "cloud_dark": Color(0.05, 0.09, 0.16), "sun_color": Color(0.70, 0.84, 1.0), "hills": Color(0.035, 0.09, 0.14),
		"clouds": 0.75, "glow": 0.5, "stars": 1.0, "fog": Color(0.07, 0.16, 0.22), "fog_density": 0.0026, "scatter": 0.05, "shade": 0.0, "lamps": 1.0,
		"shallow": Color(0.04, 0.22, 0.26), "deep": Color(0.005, 0.04, 0.09), "sky_tint": Color(0.10, 0.20, 0.32),
	},
]

var sun := DirectionalLight3D.new()
var env := Environment.new()
var preset := 1
var _sky := ShaderMaterial.new()
var _dome := ShaderMaterial.new()
var _dome_node: MeshInstance3D


func _init() -> void:
	sun.shadow_bias = 0.05
	sun.shadow_normal_bias = 1.6
	sun.directional_shadow_blend_splits = false
	sun.directional_shadow_fade_start = 0.8
	add_child(sun)
	var sky := Sky.new()
	_sky.shader = load("res://environments/shaders/day_sky.gdshader")
	_sky.set_shader_parameter("cloud_tex", load("res://textures/env/clouds.png"))
	sky.sky_material = _sky
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_sky_contribution = 0.5 # pure sky light would tint every shadow blue
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_white = 5.0
	env.fog_enabled = true
	env.fog_sky_affect = 0.0
	env.glow_intensity = 0.55
	env.glow_bloom = 0.02
	env.glow_hdr_threshold = 1.15
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 1.0
	sphere.is_hemisphere = true
	sphere.radial_segments = 32
	sphere.rings = 10
	_dome.shader = load("res://environments/shaders/cloud_dome.gdshader")
	_dome.render_priority = -100
	_dome.set_shader_parameter("cloud_tex", load("res://textures/env/clouds.png"))
	sphere.material = _dome
	_dome_node = MeshInstance3D.new()
	_dome_node.mesh = sphere
	_dome_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dome_node.custom_aabb = AABB(Vector3.ONE * -4000.0, Vector3.ONE * 8000.0)
	add_child(_dome_node)


## Switches the time of day. Returns the preset so the map can set its lamps, water and ground.
func apply(which: int) -> Dictionary:
	preset = clampi(which, 0, PRESETS.size() - 1)
	var p: Dictionary = PRESETS[preset]
	sun.rotation_degrees = p.angle
	sun.light_color = p.sun
	sun.light_energy = p.energy
	env.ambient_light_energy = p.ambient
	env.ambient_light_color = p.shadow_tone
	env.tonemap_exposure = p.exposure
	env.fog_light_color = p.fog
	env.fog_density = p.fog_density
	env.fog_sun_scatter = p.scatter
	for k in ["top", "mid", "horizon", "ground", "cloud_light", "sun_color", "hills", "clouds", "stars"]:
		_sky.set_shader_parameter(k, p[k])
	_sky.set_shader_parameter("sun_glow", p.glow)
	for k in ["cloud_light", "cloud_dark", "sun_color", "clouds"]:
		_dome.set_shader_parameter(k, p[k])
	_dome.set_shader_parameter("sun_dir", sun.basis.z)
	return p


func apply_quality() -> void:
	var s: int = Settings.get_value("shadows")
	sun.shadow_enabled = s > 0
	sun.directional_shadow_mode = [DirectionalLight3D.SHADOW_ORTHOGONAL, DirectionalLight3D.SHADOW_ORTHOGONAL, DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS, DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS][s]
	sun.directional_shadow_max_distance = Settings.detail("shadow_dist")
	env.glow_enabled = Settings.detail("glow")
	env.adjustment_enabled = false
