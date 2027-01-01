extends Node
## Autoload "Settings". Owns every user option: defaults, persistence and applying them to the engine.

signal changed(key: String)

const PATH := "user://settings.cfg"
const QUALITY_NAMES := ["Low", "Medium", "High", "Ultra", "Custom"]
const CUSTOM := 4
## Values a quality preset writes. Changing one of them afterwards switches the preset to Custom.
const PRESETS := [
	{"shadows": 0, "aa": 0, "render_scale": 0.65, "textures": 0, "characters": 0, "particles": 0, "vegetation": 0, "water": 0, "reflections": 0, "view_distance": 0, "animation_quality": 0, "secondary_motion": false, "bloom": false},
	{"shadows": 1, "aa": 1, "render_scale": 0.8, "textures": 1, "characters": 1, "particles": 1, "vegetation": 1, "water": 1, "reflections": 1, "view_distance": 1, "animation_quality": 1, "secondary_motion": true, "bloom": true},
	{"shadows": 2, "aa": 2, "render_scale": 1.0, "textures": 2, "characters": 2, "particles": 2, "vegetation": 2, "water": 2, "reflections": 1, "view_distance": 2, "animation_quality": 1, "secondary_motion": true, "bloom": true},
	{"shadows": 3, "aa": 3, "render_scale": 1.0, "textures": 2, "characters": 3, "particles": 3, "vegetation": 3, "water": 2, "reflections": 2, "view_distance": 3, "animation_quality": 1, "secondary_motion": true, "bloom": true},
]
const FPS_CHOICES := [30, 45, 60, 90, 120, 0] ## 0 = highest rate the display supports
const TIMES := ["Sunrise", "Day", "Sunset", "Night"]
const DEFAULTS := {
	"quality": 1, "fps_limit": 60, "cam_sens": 1.0, "aim_sens": 0.8, "fov": 75.0, "fp_fov": 78.0, "sfx_volume": 0.8,
	"shadows": 1, "aa": 1, "render_scale": 0.8, "textures": 1, "characters": 1, "particles": 1, "vegetation": 1, "water": 1,
	"reflections": 1, "view_distance": 1, "animation_quality": 1, "secondary_motion": true, "bloom": true,
	"dynamic_resolution": true, "reduced_effects": false, "reduced_flash": false, "cinematic_ultimate": true,
	"vibration": true, "button_scale": 1.0, "button_opacity": 0.75, "show_fps": false, "perf_overlay": false, "ai_debug": false,
	"camera_shake": true, "camera_motion": 1.0, "camera_distance": 1.0, "left_shoulder": false,
	"time_of_day": 1, "language": "", "layout": {},
}
const RANGES := {"quality": 4, "shadows": 3, "aa": 3, "textures": 2, "characters": 3, "particles": 3, "vegetation": 3, "water": 2, "reflections": 2, "view_distance": 3, "animation_quality": 1, "time_of_day": 3}

var values := DEFAULTS.duplicate()
## Resolution really used right now; below render_scale while dynamic resolution is helping.
var live_scale := 1.0
var _slow := 0.0
var _fast := 0.0
var _avg := 0.016


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_from_disk()
	Localization.install()
	apply_all()


func get_value(key: String) -> Variant:
	return values.get(key, DEFAULTS.get(key))


func set_value(key: String, value: Variant) -> void:
	if values.get(key) == value:
		return
	values[key] = value
	if key == "quality" and int(value) < CUSTOM:
		for k: String in PRESETS[value]:
			values[k] = PRESETS[value][k]
			_apply(k)
			changed.emit(k)
	elif PRESETS[0].has(key) and int(values.quality) != CUSTOM:
		values.quality = CUSTOM
		changed.emit("quality")
	_apply(key)
	changed.emit(key)
	save_to_disk()


## Densities and distances that maps and effects read. Each follows its own setting.
func detail(key: String) -> Variant:
	var calm: bool = values.reduced_effects
	match key:
		"grass": return [0.0, 0.4, 0.75, 1.0][int(values.vegetation)]
		"grass_dist": return [0.0, 34.0, 50.0, 68.0][int(values.vegetation)]
		"prop_dist": return [85.0, 125.0, 185.0, 300.0][int(values.view_distance)]
		"far": return [260.0, 380.0, 560.0, 800.0][int(values.view_distance)]
		"shadow_dist": return [25.0, 32.0, 50.0, 75.0][int(values.shadows)]
		"glow": return values.bloom and not calm
		"particles": return [0.35, 0.65, 0.9, 1.0][int(values.particles)] * (0.5 if calm else 1.0)
		"lod": return [3.0, 1.75, 1.1, 0.8][int(values.characters)]
	return null


## Highest useful frame rate of this display.
func max_refresh() -> int:
	var r := DisplayServer.screen_get_refresh_rate()
	return roundi(r) if r > 20.0 else 60


func fps_supported(fps: int) -> bool:
	return fps <= max_refresh() + 1


func reset() -> void:
	values = DEFAULTS.duplicate()
	apply_all()
	for k: String in values:
		changed.emit(k)
	save_to_disk()


## Applies a preset without touching the saved file (tests and the device check).
func use_preset(i: int) -> void:
	values.quality = i
	values.merge(PRESETS[i], true)
	values.dynamic_resolution = false
	apply_all()


func set_language(lang: String) -> void:
	values.language = lang
	_apply("language")


func apply_all() -> void:
	for k: String in values:
		_apply(k)


func _apply(key: String) -> void:
	var vp := get_viewport()
	match key:
		"characters":
			vp.mesh_lod_threshold = detail("lod")
		"fps_limit":
			Engine.max_fps = int(values.fps_limit) if int(values.fps_limit) > 0 else max_refresh()
		"sfx_volume":
			var bus := AudioServer.get_bus_index("SFX")
			if bus >= 0:
				AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(values.sfx_volume, 0.0001)))
				AudioServer.set_bus_mute(bus, values.sfx_volume <= 0.001)
		"shadows":
			var s := int(values.shadows)
			RenderingServer.directional_shadow_atlas_set_size([1024, 1024, 2048, 4096][s], true)
			RenderingServer.directional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM][s])
			vp.positional_shadow_atlas_size = [0, 512, 1024, 2048][s]
		"aa":
			vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if int(values.aa) == 1 else Viewport.SCREEN_SPACE_AA_DISABLED
			vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][int(values.aa)]
		"render_scale", "dynamic_resolution":
			_set_scale(values.render_scale)
		"language":
			Localization.apply(values.language)


func _set_scale(s: float) -> void:
	live_scale = clampf(s, 0.45, 1.0)
	get_viewport().scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	get_viewport().scaling_3d_scale = live_scale


## Dynamic resolution: steps down when frames keep missing the target, back up when there is room.
func _process(delta: float) -> void:
	if not values.dynamic_resolution or get_tree().paused or Router.busy:
		_slow = 0.0
		return
	_avg = lerpf(_avg, minf(delta, 0.25), 0.05)
	var target := 1.0 / maxf(Engine.max_fps, 30)
	if _avg > target * 1.18:
		_slow += delta
		_fast = 0.0
	elif _avg < target * 1.04:
		_fast += delta
		_slow = 0.0
	if _slow > 1.2 and live_scale > 0.5:
		_slow = 0.0
		_set_scale(live_scale - 0.06)
	elif _fast > 6.0 and live_scale < float(values.render_scale) - 0.001:
		_fast = 0.0
		_set_scale(minf(live_scale + 0.05, values.render_scale))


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
	for k: String in RANGES:
		values[k] = clampi(values[k], 0, RANGES[k])
	# a preset saved by an older version does not know the newer options yet
	if int(values.quality) < CUSTOM:
		values.merge(PRESETS[values.quality], true)
