class_name DeviceProbe
extends Node
## Only active in CI emulator builds (export feature "device_check"): regularly saves the frame the
## game rendered, because the emulator cannot reliably show Vulkan output on its own screen.

var _n := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Settings.use_preset(0)
	Settings.set_value("render_scale", 0.5) # no GPU in the emulator: fewer pixels, more frames
	while true:
		await get_tree().create_timer(4.0, true, false, true).timeout
		await RenderingServer.frame_post_draw
		var im := get_viewport().get_texture().get_image()
		_n += 1
		im.save_png("user://frame_%02d.png" % _n)
		var s := get_tree().current_scene
		var info := ""
		if s and "player" in s and s.player:
			info = "pos %s ammo %d hero %s ultimate %d eliminations %d" % [s.player.global_position.snapped(Vector3.ONE * 0.1), int(s.player.abilities.primary.get("ammo")) if "ammo" in s.player.abilities.primary else -1, s.player.hero.id, int(s.player.ultimate.percent), s.eliminations]
		var g: MatchGame = s.get("game") if s else null
		if g:
			var moving := g.director.bots.filter(func(b: AIController) -> bool: return b.hero.velocity.length() > 1.0).size()
			info += " bots %d moving %d score %d:%d phase %d left %d ai %.2f ms rss %d" % [g.director.bots.size(), moving, g.scores.get(0, 0), g.rival_score(0), g.phase, int(g.time_left), g.director.average_ms(), _rss()]
		print("[vinebit] frame %d scene %s fps %d %s" % [_n, s.name if s else "-", Engine.get_frames_per_second(), info])


## Resident memory in KB, as Android counts it.
func _rss() -> int:
	var f := FileAccess.open("/proc/self/status", FileAccess.READ)
	while f and not f.eof_reached():
		var l := f.get_line()
		if l.begins_with("VmRSS"):
			return l.get_slice(":", 1).strip_edges().to_int()
	return 0
