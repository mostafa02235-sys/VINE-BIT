class_name CutPlate
extends StyleBox
## The house shape of every VINE BIT panel and button: two cut corners, a soft vertical gradient,
## a thin border and an optional accent edge. One polygon and one line per plate.

var top := Color(0.10, 0.115, 0.14, 0.90)
var bottom := Color(0.055, 0.065, 0.085, 0.92)
var border := Color(1, 1, 1, 0.10)
var border_width := 1.5
var cut := 14.0
var accent := Color.TRANSPARENT ## coloured bar on the leading edge


static func make(p_top: Color, p_bottom: Color, p_border := Color.TRANSPARENT, p_cut := 14.0, p_accent := Color.TRANSPARENT, margins := Vector2(18, 10)) -> CutPlate:
	var s := CutPlate.new()
	s.top = p_top
	s.bottom = p_bottom
	s.border = p_border
	s.cut = p_cut
	s.accent = p_accent
	s.content_margin_left = margins.x
	s.content_margin_right = margins.x
	s.content_margin_top = margins.y
	s.content_margin_bottom = margins.y
	return s


func _draw(ci: RID, r: Rect2) -> void:
	var c := minf(cut, minf(r.size.x, r.size.y) * 0.5)
	var a := r.position
	var b := r.end
	var pts := PackedVector2Array([Vector2(a.x + c, a.y), Vector2(b.x, a.y), Vector2(b.x, b.y - c), Vector2(b.x - c, b.y), Vector2(a.x, b.y), Vector2(a.x, a.y + c)])
	var cols := PackedColorArray()
	for p in pts:
		cols.append(top.lerp(bottom, (p.y - a.y) / maxf(r.size.y, 1.0)))
	RenderingServer.canvas_item_add_polygon(ci, pts, cols)
	if accent.a > 0.0 and Localization.is_rtl():
		RenderingServer.canvas_item_add_polygon(ci, PackedVector2Array([Vector2(b.x - 4, a.y), Vector2(b.x, a.y), Vector2(b.x, b.y - c), Vector2(b.x - 4, b.y - c + 4)]), PackedColorArray([accent]))
	elif accent.a > 0.0:
		RenderingServer.canvas_item_add_polygon(ci, PackedVector2Array([Vector2(a.x, a.y + c), Vector2(a.x + 4, a.y + c - 4), Vector2(a.x + 4, b.y), Vector2(a.x, b.y)]), PackedColorArray([accent]))
	if border.a > 0.0 and border_width > 0.0:
		pts.append(pts[0])
		RenderingServer.canvas_item_add_polyline(ci, pts, PackedColorArray([border]), border_width, true)
