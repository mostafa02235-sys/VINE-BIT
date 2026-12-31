class_name Shine
extends Control
## A light that sweeps over a primary button every few seconds.

var every := 3.6
var _t := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_t = randf() * 1.5


func _process(delta: float) -> void:
	_t = fmod(_t + delta, every)
	if _t < 0.8:
		queue_redraw()


func _draw() -> void:
	if _t >= 0.75:
		return
	var x := lerpf(-size.y, size.x + size.y, _t / 0.75)
	var w := size.y * 0.55
	draw_colored_polygon(PackedVector2Array([Vector2(x, size.y), Vector2(x + size.y * 0.5, 0), Vector2(x + size.y * 0.5 + w, 0), Vector2(x + w, size.y)]), Color(1, 1, 1, 0.34))
