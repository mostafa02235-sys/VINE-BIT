class_name ControlLayout
## Default button places plus the player's own changes (Settings "layout": id -> [dx, dy, scale]).

## id: [corner, offset, radius]
const BUTTONS := {
	"attack": [Vector2(1, 1), Vector2(-172, -160), 68.0],
	"jump": [Vector2(1, 1), Vector2(-62, -84), 45.0],
	"crouch": [Vector2(1, 1), Vector2(-56, -196), 40.0],
	"recharge": [Vector2(1, 1), Vector2(-296, -76), 39.0],
	"view": [Vector2(1, 1), Vector2(-50, -298), 35.0],
	"ability_0": [Vector2(1, 1), Vector2(-160, -292), 43.0],
	"ability_1": [Vector2(1, 1), Vector2(-298, -190), 43.0],
	"ability_2": [Vector2(1, 1), Vector2(-290, -326), 58.0],
	"sprint": [Vector2(0, 1), Vector2(340, -88), 41.0],
	"command": [Vector2(0, 1), Vector2(330, -196), 34.0],
	"joystick": [Vector2(0, 1), Vector2(178, -168), 88.0],
}


static func change(id: String) -> Array:
	return (Settings.get_value("layout") as Dictionary).get(id, [0.0, 0.0, 1.0])


static func position_of(id: String, safe: Rect2, changes: Dictionary) -> Vector2:
	var b: Array = BUTTONS[id]
	var c: Array = changes.get(id, [0.0, 0.0, 1.0])
	return safe.position + safe.size * (b[0] as Vector2) + (b[1] as Vector2) * float(Settings.get_value("button_scale")) + Vector2(c[0], c[1])


static func radius_of(id: String, changes: Dictionary) -> float:
	return float(BUTTONS[id][2]) * float(Settings.get_value("button_scale")) * float(changes.get(id, [0, 0, 1.0])[2])


static func safe_rect(c: Control) -> Rect2:
	var probe := Control.new()
	c.add_child(probe)
	UIKit.fit_safe_area(probe, 18)
	var r := Rect2(Vector2(probe.offset_left, probe.offset_top), c.size + Vector2(probe.offset_right - probe.offset_left, probe.offset_bottom - probe.offset_top))
	probe.queue_free()
	return r
