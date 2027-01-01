class_name AIDebug
extends Control
## Developer overlay for bots: state, target, route, senses, last known position, cover, ability choice
## and cost. Off by default; Settings > Controls > Bot debug overlay.

var game: MatchGame
var _font: Font


func setup(g: MatchGame) -> void:
	game = g
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = UIKit.font("semi")
	visible = Settings.get_value("ai_debug")
	Settings.changed.connect(func(k: String) -> void:
		if k == "ai_debug":
			visible = Settings.get_value("ai_debug"))


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()


func _line(cam: Camera3D, a: Vector3, b: Vector3, c: Color, w := 2.0) -> void:
	if not cam.is_position_behind(a) and not cam.is_position_behind(b):
		draw_line(cam.unproject_position(a), cam.unproject_position(b), c, w, true)


func _spot(cam: Camera3D, p: Vector3, c: Color, mark: String) -> void:
	if p == Vector3.INF or cam.is_position_behind(p):
		return
	var s := cam.unproject_position(p)
	draw_arc(s, 9, 0, TAU, 16, c, 2.0, true)
	draw_string(_font, s + Vector2(12, 5), mark, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, c)


func _draw() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var d := game.director
	var head := "AI %.2f ms per tick   worst %.1f ms   now %.2f ms   bots %d   rays %.1f per tick   paths %d   stuck %d" % [d.average_ms(), float(d.stats.worst) / 1000.0, d.last_usec / 1000.0, d.bots.size(), float(d.stats.rays) / maxf(float(d.stats.ticks), 1.0), d.stats.paths, d.stats.stuck]
	draw_rect(Rect2(size.x * 0.5 - 430, 92, 860, 26), Color(0, 0, 0, 0.6))
	draw_string(_font, Vector2(size.x * 0.5 - 420, 111), head, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, UIKit.WHITE)
	for b in d.bots:
		if not is_instance_valid(b.hero) or not b.hero.health.is_alive():
			continue
		var i := b.debug()
		var c := game.color_of(b.hero.team)
		var at := b.hero.global_position
		var path: PackedVector3Array = i.path
		var from := at + Vector3.UP * 0.3
		for k in range(maxi(int(i.index), 0), path.size()):
			_line(cam, from, path[k] + Vector3.UP * 0.3, Color(c, 0.75))
			from = path[k] + Vector3.UP * 0.3
		# field of view, drawn 8 m long
		for s: float in [-0.5, 0.5]:
			var a := b.hero.rig.yaw + deg_to_rad(float(i.fov)) * s
			_line(cam, at + Vector3.UP * 0.2, at + Vector3(-sin(a), 0.03, -cos(a)) * 8.0, Color(UIKit.GOLD, 0.5), 1.0)
		_spot(cam, i.last, UIKit.EMBER, "last seen")
		_spot(cam, i.cover, UIKit.GREEN, "cover")
		var top := at + Vector3.UP * 2.6
		if cam.is_position_behind(top) or cam.global_position.distance_to(top) > 90.0:
			continue
		var p := cam.unproject_position(top)
		var lines := ["%s  [%s]" % [b.hero.display_name, i.role], "%s: %s" % [i.state, i.action], "target %s%s" % [i.target, "" if i.visible else " (not seen)"], "ability %s   danger %.1f" % [i.ability, i.pressure], "sight %d m   %.2f ms" % [i.sight, i.ms]]
		draw_rect(Rect2(p + Vector2(-95, -84), Vector2(190, 84)), Color(0, 0, 0, 0.55))
		for k in lines.size():
			draw_string(_font, p + Vector2(-90, -69 + k * 16), lines[k], HORIZONTAL_ALIGNMENT_LEFT, 182, 14, c.lightened(0.35) if k == 0 else UIKit.WHITE)
