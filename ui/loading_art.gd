class_name LoadingArt
extends Control
## Loading backdrop: the current hero's portrait between slanted bands in the hero's colour.

var _t := 0.0
var _face: Texture2D
var _color := UIKit.GREEN


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visibility_changed.connect(_pick)
	_pick()


func _pick() -> void:
	if is_visible_in_tree():
		var h := HeroRegistry.hero(GameState.hero_id)
		_face = h.portrait
		_color = h.accent


func _process(delta: float) -> void:
	if is_visible_in_tree():
		_t += delta
		queue_redraw()


func _band(x: float, w: float, c: Color) -> void:
	var s := size.y * 0.32
	draw_colored_polygon(PackedVector2Array([Vector2(x + s, 0), Vector2(x + w + s, 0), Vector2(x + w, size.y), Vector2(x, size.y)]), c)


func _draw() -> void:
	var rtl := is_layout_rtl()
	var cx := size.x * (0.30 if rtl else 0.62)
	_band(cx - 250, 560, Color(_color.darkened(0.72), 0.9))
	_band(cx + 330 + sin(_t * 0.8) * 10.0, 46, Color(_color, 0.75))
	_band(cx - 330 - sin(_t * 0.8) * 10.0, 20, Color(UIKit.PURPLE, 0.7))
	for i in 9:
		var y := fmod(i * 97.0 - _t * (20.0 + i * 5.0), size.y + 40.0)
		if y < 0.0:
			y += size.y + 40.0
		var k := 5.0 + i % 3 * 3.0
		draw_rect(Rect2(cx - 230 + i * 58.0, y - 20.0, k, k), Color(_color.lightened(0.3), 0.5))
	if _face:
		var h := size.y * 0.80
		var w := h * _face.get_width() / _face.get_height()
		draw_texture_rect(_face, Rect2(cx - w * 0.5 + 60, size.y * 0.06, w, h), false)
	# the text area below stays calm
	draw_polygon(PackedVector2Array([Vector2(0, size.y * 0.52), Vector2(size.x, size.y * 0.52), size, Vector2(0, size.y)]), PackedColorArray([Color(UIKit.INK, 0.0), Color(UIKit.INK, 0.0), UIKit.INK, UIKit.INK]))
