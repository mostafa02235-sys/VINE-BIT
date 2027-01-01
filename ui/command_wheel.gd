class_name CommandWheel
extends Control
## Ring of team commands. Opened with the speech button; tap a slice, or slide from the button and let go.
## The middle places a marker on the spot under the crosshair.

signal chosen(kind: String)

const ITEMS := [["attack", "Attack!", "attack"], ["defend", "Defend!", "shield"], ["follow", "Follow Me!", "forward"], ["group", "Group Up!", "friends"], ["help", "Need Help!", "heart"], ["enemy", "Enemy Here!", "target"], ["retreat", "Retreat!", "back"], ["ultimate", "Ultimate Ready!", "flame"], ["thanks", "Thanks!", "plus"]]
const OUTER := 228.0
const INNER := 82.0

var _icons := {}
var _hover := -2
var _opened := 0.0


static func text_of(kind: String) -> String:
	for i: Array in ITEMS:
		if i[0] == kind:
			return i[1]
	return "Look here!"


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	z_index = 20
	for i: Array in ITEMS:
		_icons[i[2]] = UIKit.icon(i[2])
	_icons.target = UIKit.icon("target")


func open() -> void:
	visible = true
	_hover = -2
	_opened = 0.0
	Sfx.play("ui_tap", -6)
	queue_redraw()


func close() -> void:
	visible = false


func middle() -> Vector2:
	return Vector2(size.x * 0.5, size.y * 0.5)


func slice_position(i: int) -> Vector2:
	return middle() + Vector2.from_angle(-PI / 2.0 + TAU * i / ITEMS.size()) * (OUTER + INNER) * 0.5


## -1 = middle, -2 = outside.
func _at(p: Vector2) -> int:
	var d := p - middle()
	if d.length() < INNER:
		return -1
	if d.length() > OUTER + 26.0:
		return -2
	return posmod(roundi((d.angle() + PI / 2.0) / TAU * ITEMS.size()), ITEMS.size())


func _process(delta: float) -> void:
	if visible:
		_opened += delta
		queue_redraw()


func _input(e: InputEvent) -> void:
	if not visible:
		return
	if e is InputEventScreenDrag:
		var h := _at(e.position)
		if h != -2:
			_hover = h
			get_viewport().set_input_as_handled()
	elif e is InputEventScreenTouch:
		var at := _at(e.position)
		if e.pressed:
			if at == -2:
				close()
			else:
				_hover = at
				get_viewport().set_input_as_handled()
		elif at != -2 and _hover != -2:
			get_viewport().set_input_as_handled()
			close()
			chosen.emit("ping" if at == -1 else String(ITEMS[at][0]))


func _draw() -> void:
	var k := ease(clampf(_opened * 7.0, 0.0, 1.0), 0.4)
	var c := middle()
	var n := ITEMS.size()
	var f := UIKit.font("bold")
	for i in n:
		var a := -PI / 2.0 + TAU * i / n
		var half := TAU / n * 0.5 - 0.018
		var pts := PackedVector2Array()
		for s in 9:
			pts.append(c + Vector2.from_angle(a - half + half * 2.0 * s / 8.0) * OUTER * k)
		for s in 9:
			pts.append(c + Vector2.from_angle(a + half - half * 2.0 * s / 8.0) * INNER * k)
		if k > 0.2:
			draw_colored_polygon(pts, Color(UIKit.GREEN, 0.85) if i == _hover else Color(0.04, 0.05, 0.07, 0.80))
		var col := UIKit.INK if i == _hover else UIKit.WHITE
		var m := c + Vector2.from_angle(a) * (OUTER + INNER) * 0.5 * k
		draw_texture_rect(_icons[ITEMS[i][2]], Rect2(m - Vector2(17, 30), Vector2(34, 34)), false, col)
		var t := Localization.t(ITEMS[i][1])
		var px := 18
		var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		draw_string(f, m + Vector2(-w * 0.5, 24), t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)
	draw_circle(c, (INNER - 6.0) * k, Color(UIKit.GOLD, 0.9) if _hover == -1 else Color(0.04, 0.05, 0.07, 0.85))
	var dark := UIKit.INK if _hover == -1 else UIKit.GOLD
	draw_texture_rect(_icons.target, Rect2(c - Vector2(18, 32), Vector2(36, 36)), false, dark)
	var pt := Localization.t("Mark spot")
	draw_string(f, c + Vector2(-f.get_string_size(pt, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x * 0.5, 26), pt, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, dark)
