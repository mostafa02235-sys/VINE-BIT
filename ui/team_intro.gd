class_name TeamIntro
extends ColorRect
## Shows the exact line-up of the next match, then loads the arena. Built by the same roster the match uses.

const SECONDS := 4.5

var config: MatchConfig
var _left := SECONDS
var _bar: ProgressBar
var _gone := false


## Prepares the line-up and opens the introduction on top of `parent`.
static func open(parent: Node, c: MatchConfig) -> TeamIntro:
	var t := TeamIntro.new()
	t.config = c
	GameState.match_config = c
	GameState.roster = MatchRoster.build(c)
	parent.add_child(t)
	return t


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 30
	theme = UIKit.theme()
	color = Color(0.020, 0.026, 0.038, 1.0)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var safe := Control.new()
	safe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(safe)
	UIKit.fit_safe_area(safe)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.add_theme_constant_override("separation", 10)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	safe.add_child(v)
	var ffa := config.mode == "ffa"
	var t := UIKit.label("FREE FOR ALL" if ffa else "TEAM DEATHMATCH", 54, UIKit.WHITE, true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var sub := UIKit.label("VINE ARENA  ·  %s  ·  %s" % [Localization.t(AIDifficulty.NAMES[config.difficulty]), Localization.f("First to %d", config.limit)], 24, UIKit.MUTED)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub)
	if ffa:
		v.add_child(_line(GameState.roster, 8))
	else:
		v.add_child(_team(0, "YOUR TEAM"))
		var vs := UIKit.label("VS", 46, UIKit.GOLD, true)
		vs.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(vs)
		v.add_child(_team(1, "ENEMY TEAM"))
	_bar = UIKit.bar(UIKit.GREEN, 5)
	_bar.max_value = SECONDS
	_bar.step = 0.0
	_bar.custom_minimum_size.x = 420
	_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(_bar)
	var go := UIKit.button("Start now", "", true, 26, Vector2(200, 56))
	go.name = "StartNow"
	go.pressed.connect(_go)
	go.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(go)
	Sfx.play("ui_play", -4)


func _draw() -> void:
	var ffa := config.mode == "ffa"
	var s := size.y * 0.35
	for b: Array in [[-0.02, 0.10, MatchRoster.color(0, ffa)], [0.90, 0.12, MatchRoster.color(1, ffa)], [0.125, 0.012, UIKit.PURPLE], [0.868, 0.012, UIKit.PURPLE]]:
		var x: float = size.x * float(b[0]) - s * 0.5
		var w: float = size.x * float(b[1])
		draw_colored_polygon(PackedVector2Array([Vector2(x + s, 0), Vector2(x + s + w, 0), Vector2(x + w, size.y), Vector2(x, size.y)]), Color((b[2] as Color).darkened(0.55), 0.8))


func _team(team: int, title: String) -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	var col := MatchRoster.color(team, false)
	var l := UIKit.label(title, 22, col.lightened(0.25), true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	v.add_child(_line(GameState.roster.filter(func(i: Dictionary) -> bool: return i.team == team), 8))
	return v


func _line(list: Array, per_row: int) -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	var row: HBoxContainer
	for i in list.size():
		if i % per_row == 0:
			row = HBoxContainer.new()
			row.alignment = BoxContainer.ALIGNMENT_CENTER
			row.add_theme_constant_override("separation", 12)
			v.add_child(row)
		var c := _card(list[i])
		row.add_child(c)
		UIKit.pop_in(c, Vector2.ZERO, 0.15 + 0.09 * i)
	return v


func _card(i: Dictionary) -> Control:
	var col := MatchRoster.color(i.team, config.mode == "ffa")
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(168, 0)
	p.add_theme_stylebox_override("panel", CutPlate.make(Color(col.darkened(0.55), 0.9), Color(0.05, 0.06, 0.08, 0.95), col if i.bot else UIKit.WHITE, 12, Color.TRANSPARENT, Vector2(8, 8)))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	p.add_child(v)
	var top := HBoxContainer.new()
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_theme_constant_override("separation", 8)
	v.add_child(top)
	top.add_child(MatchUi.portrait(i.hero, 84, col))
	top.add_child(BotIcon.make(i.seed, col, 40))
	var n := MatchUi.name_tag(i.name, i.bot, 21)
	n.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(n)
	var h := UIKit.label(HeroRegistry.hero(i.hero).display_name + ("" if not i.bot else "  ·  " + Localization.t(AIPersonality.NAMES[i.personality])), 16, UIKit.MUTED)
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(h)
	return p


func _process(delta: float) -> void:
	if _gone:
		return
	_left -= delta
	_bar.value = SECONDS - _left
	if _left <= 0.0:
		_go()


func _go() -> void:
	if _gone or Router.busy:
		return
	_gone = true
	Router.go(Router.ARENA, "VINE ARENA", "Use the speech button to call your team: attack, defend, follow or group up.")
