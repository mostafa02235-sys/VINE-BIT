class_name PerfOverlay
extends PanelContainer
## Developer overlay: live measurements of this device, straight from the engine's monitors.
## Turned on in Settings > Graphics > Performance overlay.

var _label: Label
var _frames: Array[float] = []
var _wait := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	z_index = 50
	add_theme_stylebox_override("panel", UIKit.plate(Color(0, 0, 0, 0.62), 0, 6))
	_label = UIKit.label("", 17, UIKit.WHITE)
	_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	add_child(_label)
	position = Vector2(24, 92)
	Settings.changed.connect(func(k: String) -> void:
		if k == "perf_overlay":
			_toggle())
	_toggle()


func _toggle() -> void:
	visible = Settings.get_value("perf_overlay")
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), visible)


func _process(delta: float) -> void:
	if not visible:
		return
	_frames.append(delta)
	if _frames.size() > 240:
		_frames.pop_front()
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 0.4
	_label.text = report()


## One percent low = average of the slowest 1% of the last 240 frames.
func report() -> String:
	var sorted := _frames.duplicate()
	sorted.sort()
	sorted.reverse()
	var n := maxi(1, int(sorted.size() * 0.01))
	var worst := 0.0
	for i in mini(n, sorted.size()):
		worst += sorted[i] / n
	var rid := get_viewport().get_viewport_rid()
	var res := Vector2(get_viewport().size) * Settings.live_scale
	return "\n".join([
		"FPS %d   1%% low %d   limit %d" % [Engine.get_frames_per_second(), roundi(1.0 / maxf(worst, 0.0001)), Engine.max_fps],
		"Frame %.1f ms   logic %.1f   physics %.1f" % [1000.0 / maxf(Engine.get_frames_per_second(), 1.0), Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0],
		"Render CPU %.1f ms   GPU %.1f ms" % [RenderingServer.viewport_get_measured_render_time_cpu(rid), RenderingServer.viewport_get_measured_render_time_gpu(rid)],
		"Draw calls %d   objects %d" % [Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)],
		"Triangles %s k" % str(snappedf(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0, 0.1)),
		"Video memory %d MB   textures %d MB" % [int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0), int(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0)],
		"3D size %d x %d (%d%%)" % [int(res.x), int(res.y), roundi(Settings.live_scale * 100.0)],
		"%s  %s" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_current_rendering_method()],
	])
