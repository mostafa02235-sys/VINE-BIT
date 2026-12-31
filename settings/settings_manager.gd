extends Node
## Autoload "Settings". Owns every user option: defaults, persistence and applying them to the engine.

signal changed(key: String)

const PATH := "user://settings.cfg"
const QUALITY_NAMES := ["Low", "Medium", "High", "Ultra"]
## Values a quality preset writes. Each one can still be changed on its own afterwards.
const PRESETS := [
	{"shadows": 0, "aa": 0, "render_scale": 0.65},
	{"shadows": 1, "aa": 1, "render_scale": 0.8},
	{"shadows": 2, "aa": 2, "render_scale": 1.0},
	{"shadows": 2, "aa": 3, "render_scale": 1.0},
]
## Scene-density values read by maps and effects (not directly user editable).
const DETAIL := [
	{"grass": 0.0, "grass_dist": 0.0, "prop_dist": 95.0, "shadow_dist": 25.0, "glow": false, "particles": 0.4, "lod": 3.0},
	{"grass": 0.35, "grass_dist": 32.0, "prop_dist": 130.0, "shadow_dist": 35.0, "glow": false, "particles": 0.7, "lod": 2.0},
	{"grass": 0.7, "grass_dist": 46.0, "prop_dist": 190.0, "shadow_dist": 55.0, "glow": true, "particles": 1.0, "lod": 1.25},
	{"grass": 1.0, "grass_dist": 62.0, "prop_dist": 300.0, "shadow_dist": 80.0, "glow": true, "particles": 1.0, "lod": 1.0},
]
const DEFAULTS := {
	"quality": 1, "fps_limit": 60, "cam_sens": 1.0, "aim_sens": 0.8, "fov": 75.0, "sfx_volume": 0.8,
	"shadows": 1, "aa": 1, "render_scale": 0.8, "vibration": true, "button_scale": 1.0,
	"button_opacity": 0.75, "show_fps": false, "camera_shake": true, "layout": {},
}

var values := DEFAULTS.duplicate()


func _ready() -> void:
	load_from_disk()
	apply_all()


func get_value(key: String) -> Variant:
	return values.get(key, DEFAULTS.get(key))


func set_value(key: String, value: Variant) -> void:
	if values.get(key) == value:
		return
	values[key] = value
	if key == "quality":
		for k: String in PRESETS[value]:
			values[k] = PRESETS[value][k]
			_apply(k)
			changed.emit(k)
	_apply(key)
	changed.emit(key)
	save_to_disk()


func detail(key: String) -> Variant:
	return DETAIL[int(values.quality)][key]


func reset() -> void:
	values = DEFAULTS.duplicate()
	apply_all()
	for k: String in values:
		changed.emit(k)
	save_to_disk()


func apply_all() -> void:
	for k: String in values:
		_apply(k)


func _apply(key: String) -> void:
	var vp := get_viewport()
	match key:
		"quality":
			vp.mesh_lod_threshold = detail("lod")
		"fps_limit":
			Engine.max_fps = int(values.fps_limit)
		"sfx_volume":
			var bus := AudioServer.get_bus_index("SFX")
			if bus >= 0:
				AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(values.sfx_volume, 0.0001)))
				AudioServer.set_bus_mute(bus, values.sfx_volume <= 0.001)
		"shadows":
			RenderingServer.directional_shadow_atlas_set_size([1024, 1024, 2048][int(values.shadows)], true)
			vp.positional_shadow_atlas_size = [0, 512, 1024][int(values.shadows)]
		"aa":
			vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if int(values.aa) == 1 else Viewport.SCREEN_SPACE_AA_DISABLED
			vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][int(values.aa)]
		"render_scale":
			vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
			vp.scaling_3d_scale = clampf(values.render_scale, 0.5, 1.0)


func vibrate(ms: int) -> void:
	if values.vibration and OS.has_feature("mobile"):
		Input.vibrate_handheld(ms)


func save_to_disk() -> void:
	var cfg := ConfigFile.new()
	for k: String in values:
		cfg.set_value("settings", k, values[k])
	cfg.save(PATH)


func load_from_disk() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	for k: String in DEFAULTS:
		var v: Variant = cfg.get_value("settings", k, DEFAULTS[k])
		if typeof(v) == typeof(DEFAULTS[k]):
			values[k] = v
	values.quality = clampi(values.quality, 0, 3)
	values.shadows = clampi(values.shadows, 0, 2)
	values.aa = clampi(values.aa, 0, 3)
