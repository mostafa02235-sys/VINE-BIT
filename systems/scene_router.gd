extends CanvasLayer
## Autoload "Router". Fades out, streams the next scene on a thread with real progress, fades in.

signal scene_ready(path: String)

const LOBBY := "res://scenes/lobby.tscn"
const ARENA := "res://scenes/vine_arena.tscn"

var busy := false
var _shade: ColorRect
var _bar: ProgressBar
var _label: Label
var _tip: Label


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	if OS.has_feature("device_check"):
		add_child(DeviceProbe.new())
	_shade = ColorRect.new()
	_shade.color = UIKit.INK
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shade.modulate.a = 0.0
	_shade.visible = false
	add_child(_shade)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	box.offset_left = 90
	box.offset_right = -90
	box.offset_top = -120
	box.offset_bottom = -44
	box.add_theme_constant_override("separation", 6)
	_shade.add_child(box)
	_label = UIKit.label("", 40, UIKit.WHITE, true)
	box.add_child(_label)
	_tip = UIKit.label("", 20, UIKit.MUTED)
	box.add_child(_tip)
	_bar = UIKit.bar(UIKit.GREEN, 6)
	box.add_child(_bar)


func go(path: String, title := "", tip := "") -> void:
	if busy:
		return
	busy = true
	_label.text = title
	_tip.text = tip
	_bar.value = 0
	_shade.visible = true
	_shade.mouse_filter = Control.MOUSE_FILTER_STOP
	var tw := create_tween()
	tw.tween_property(_shade, "modulate:a", 1.0, 0.25)
	await tw.finished
	ResourceLoader.load_threaded_request(path)
	var progress := []
	while true:
		var st := ResourceLoader.load_threaded_get_status(path, progress)
		_bar.value = lerpf(_bar.value, progress[0] * 80.0, 0.35)
		if st == ResourceLoader.THREAD_LOAD_LOADED:
			break
		if st != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			push_error("Could not load " + path)
			busy = false
			_shade.visible = false
			return
		await get_tree().process_frame
	await swap(ResourceLoader.load_threaded_get(path))
	scene_ready.emit(path)


## Changes to an already loaded scene and waits until it reports that it has finished building.
func swap(scene: PackedScene) -> void:
	busy = true
	_shade.visible = true
	_shade.modulate.a = 1.0
	get_tree().paused = false
	get_tree().change_scene_to_packed(scene)
	await get_tree().scene_changed
	var root := get_tree().current_scene
	while root.has_method("is_built") and not root.is_built():
		if root.has_method("build_progress"):
			_bar.value = maxf(_bar.value, 80.0 + 20.0 * root.build_progress())
		await get_tree().process_frame
	_bar.value = 100
	# let a few frames render behind the shade so pipelines compile unseen
	for i in 4:
		await get_tree().process_frame
	var tw := create_tween()
	tw.tween_property(_shade, "modulate:a", 0.0, 0.45)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	await tw.finished
	_shade.visible = false
	busy = false
	print("[vinebit] scene ready: ", get_tree().current_scene.name)
