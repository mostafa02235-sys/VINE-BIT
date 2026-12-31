class_name VineLogo
extends Control
## Animated VINE BIT logo drawn in code. `t` 0..1 grows the vine mark, then reveals the letters.

var t := 1.0:
	set(v):
		t = v
		queue_redraw()
var mark_only := false


func _draw() -> void:
	var h := size.y
	var u := h / 100.0
	var c := Vector2(size.x * 0.5, h * 0.5) if mark_only else Vector2(h * 0.55, h * 0.5)
	var g := clampf(t / 0.55, 0, 1)
	g = 1.0 - pow(1.0 - g, 3.0)
	# hexagon frame drawn as a growing stroke
	var hex := PackedVector2Array()
	for i in 7:
		hex.append(c + Vector2.UP.rotated(i * TAU / 6.0) * 46 * u)
	_grow(hex, g, UIKit.GREEN, 5.5 * u)
	# V made of two vines that curl at the tips
	for s in [-1.0, 1.0]:
		var p := PackedVector2Array()
		for i in 25:
			var k := i / 24.0
			p.append(c + Vector2(s * (24.0 * k + 3.5 * sin(k * PI)), 24.0 - 44.0 * k) * u)
		for i in 9:
			var a := i / 8.0 * 3.6
			p.append(c + Vector2(s * (24.0 - 7.0 * (1.0 - cos(a)) * (1.0 - i / 14.0)), -20.0 - 7.0 * sin(a) * (1.0 - i / 14.0)) * u)
		_grow(p, g, UIKit.WHITE, 8.5 * u)
	# pixel "bits" breaking off the frame
	for i in 5:
		var k := clampf((t - 0.42 - i * 0.05) / 0.18, 0, 1)
		var a := -0.35 - i * 0.16
		var r := (50.0 + i * 6.0) * u
		var q := (9.0 - i * 1.3) * u * k
		draw_rect(Rect2(c + Vector2(cos(a), sin(a)) * r - Vector2(q, q) * 0.5, Vector2(q, q)), Color(UIKit.GREEN, k * (1.0 - i * 0.13)))
	if mark_only:
		return
	var f := UIKit.font("black")
	var fs := int(92 * u)
	var x := h * 1.22
	var n := 0
	for word: Array in [["VINE", UIKit.WHITE], ["BIT", UIKit.GREEN]]:
		for ch: String in word[0]:
			var k := clampf((t - 0.45 - n * 0.045) / 0.25, 0, 1)
			var e := 1.0 - pow(1.0 - k, 3.0)
			draw_string(f, Vector2(x, h * 0.5 + 32 * u + (1.0 - e) * 26 * u), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(word[1], e))
			x += f.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			n += 1
		x += 18 * u


func width_for(h: float) -> float:
	var fs := int(92 * h / 100.0)
	return h * 1.22 + UIKit.font("black").get_string_size("VINEBIT", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 0.18 * h + 0.1 * h


func _grow(p: PackedVector2Array, k: float, col: Color, w: float) -> void:
	if k <= 0.001:
		return
	var total := 0.0
	for i in p.size() - 1:
		total += p[i].distance_to(p[i + 1])
	var left := total * k
	var out := PackedVector2Array([p[0]])
	for i in p.size() - 1:
		var d := p[i].distance_to(p[i + 1])
		if d >= left:
			out.append(p[i].lerp(p[i + 1], left / d))
			break
		out.append(p[i + 1])
		left -= d
	if out.size() > 1:
		draw_polyline(out, col, w, true)
		draw_circle(out[0], w * 0.5, col, true, -1, true)
		draw_circle(out[-1], w * 0.5, col, true, -1, true)
