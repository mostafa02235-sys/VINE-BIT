class_name BotIcon
extends Control
## Generated emblem for a bot profile: a badge shape, two colours and a symbol, all taken from its seed.
## Seed 0 is the human player and gets a plain star.

const SIGNS := 8

var color := Color.WHITE
var _seed := 0


static func make(icon_seed: int, team_color: Color, px := 34.0) -> BotIcon:
	var b := BotIcon.new()
	b._seed = icon_seed
	b.color = team_color
	b.custom_minimum_size = Vector2(px, px)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return b


func _ring(n: int, r: float, turn := 0.0, squeeze := 1.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in n:
		out.append(size * 0.5 + Vector2.from_angle(turn + TAU * i / n) * r * (1.0 if i % 2 == 0 else squeeze))
	return out


func _draw() -> void:
	var r := minf(size.x, size.y) * 0.5
	var c := size * 0.5
	var hue := fposmod(_seed * 0.6180339, 1.0)
	var back := Color.from_hsv(hue, 0.62, 0.42) if _seed else UIKit.GREEN_DIM
	var fore := Color.from_hsv(fposmod(hue + 0.45, 1.0), 0.30, 1.0) if _seed else UIKit.WHITE
	var sides: int = [6, 8, 4, 5][(_seed / 7) % 4] if _seed else 6
	var outline := _ring(sides, r - 1.0, PI / sides if sides % 2 == 0 else -PI / 2.0)
	draw_colored_polygon(outline, back)
	outline.append(outline[0])
	draw_polyline(outline, color, maxf(2.0, r * 0.13), true)
	var s := r * 0.50
	match _seed % SIGNS if _seed else 0:
		0: draw_colored_polygon(_ring(10, s * 1.15, -PI / 2.0, 0.45), fore)
		1: draw_arc(c, s * 0.75, 0, TAU, 24, fore, s * 0.42, true)
		2: draw_colored_polygon(PackedVector2Array([c + Vector2(s * 0.35, -s), c + Vector2(-s * 0.6, s * 0.15), c + Vector2(-s * 0.02, s * 0.15), c + Vector2(-s * 0.35, s), c + Vector2(s * 0.6, -s * 0.2), c + Vector2(s * 0.05, -s * 0.2)]), fore)
		3:
			for k in 3:
				draw_line(c + Vector2(-s * 0.8, s * (0.7 - k * 0.55)), c + Vector2(0, s * (0.1 - k * 0.55)), fore, s * 0.26, true)
				draw_line(c + Vector2(s * 0.8, s * (0.7 - k * 0.55)), c + Vector2(0, s * (0.1 - k * 0.55)), fore, s * 0.26, true)
		4:
			draw_circle(c + Vector2(-s * 0.15, 0), s * 0.95, fore)
			draw_circle(c + Vector2(s * 0.32, -s * 0.18), s * 0.78, back)
		5: draw_colored_polygon(_ring(4, s * 1.1, -PI / 2.0, 0.62), fore)
		6:
			draw_line(c - Vector2(s, s) * 0.75, c + Vector2(s, s) * 0.75, fore, s * 0.38, true)
			draw_line(c + Vector2(s, -s) * 0.75, c + Vector2(-s, s) * 0.75, fore, s * 0.38, true)
		7:
			draw_colored_polygon(_ring(3, s * 1.1, -PI / 2.0), fore)
			draw_circle(c + Vector2(0, s * 0.05), s * 0.3, back)
