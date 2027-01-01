class_name Scoreboard
extends VBoxContainer
## Live and final table of a match. Every number comes from MatchStats.

const COLS := [["Eliminations", "eliminations", 62, "E"], ["Deaths", "deaths", 62, "D"], ["Assists", "assists", 62, "A"], ["Damage", "dealt", 104, ""], ["Received", "taken", 104, ""], ["Blocked", "blocked", 96, ""], ["Healing", "healing", 96, ""], ["Ultimates", "ultimates", 92, ""], ["Accuracy", "accuracy", 92, ""]]

var game: MatchGame
var _rows := {} ## Entry -> Array[Label]
var _plates := {}
var _totals := {}
var _wait := 0.0
var _live := true
var _order: Array = []


func setup(g: MatchGame, live := true) -> void:
	game = g
	_live = live
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 4)
	_build()


func _process(delta: float) -> void:
	_wait -= delta
	if not _live or not is_visible_in_tree() or _wait > 0.0:
		return
	_wait = 0.5
	if _sorted() != _order:
		_build()
	else:
		_fill()


func _sorted() -> Array:
	var all: Array = game.stats.ranking()
	if game.is_ffa():
		all.sort_custom(func(a: MatchStats.Entry, b: MatchStats.Entry) -> bool: return a.eliminations > b.eliminations or (a.eliminations == b.eliminations and a.rating() > b.rating()))
		return all
	return all.filter(func(e: MatchStats.Entry) -> bool: return e.team == 0) + all.filter(func(e: MatchStats.Entry) -> bool: return e.team != 0)


func _build() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_rows.clear()
	_totals.clear()
	_order = _sorted()
	add_child(_head())
	var h := 33.0 if _order.size() > 10 else (41.0 if _live else 36.0)
	var team := -1
	for i in _order.size():
		var e: MatchStats.Entry = _order[i]
		if not game.is_ffa() and e.team != team:
			team = e.team
			add_child(_team_line(team))
		add_child(_row(e, i, h))
	_fill()


func _cell(text: String, width: float, px := 20, color := UIKit.WHITE) -> Label:
	var l := UIKit.label(text, px, color, false, "bold")
	l.custom_minimum_size.x = width
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l


func _head() -> Control:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 4)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.add_child(sp)
	for c: Array in COLS:
		r.add_child(_cell(c[0] if c[3] == "" else c[3], c[2], 16, UIKit.MUTED))
	return r


func _team_line(team: int) -> Control:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 12)
	var col := game.color_of(team)
	var b := ColorRect.new()
	b.color = col
	b.custom_minimum_size = Vector2(6, 26)
	r.add_child(b)
	r.add_child(UIKit.label("YOUR TEAM" if team == 0 else "ENEMY TEAM", 22, col.lightened(0.25), true))
	var s := UIKit.label("", 24, UIKit.WHITE, true)
	_totals[team] = s
	r.add_child(s)
	return r


func _row(e: MatchStats.Entry, rank: int, h: float) -> Control:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var me := e.hero == game.player
	var col := game.color_of(e.team)
	var s := UIKit.plate(Color(col, 0.30 if me else 0.11), 0, 4, UIKit.WHITE if me else Color.TRANSPARENT, 2 if me else 0)
	s.set_content_margin_all(1)
	p.add_theme_stylebox_override("panel", s)
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 4)
	p.add_child(r)
	if game.is_ffa():
		r.add_child(_cell(str(rank + 1), 30, 20, UIKit.MUTED))
	r.add_child(MatchUi.portrait(e.hero_id, h - 3.0, col))
	r.add_child(BotIcon.make(e.icon, col, h - 8.0))
	r.add_child(MatchUi.name_tag(e.name, e.bot, 21))
	var fill := Control.new()
	fill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.add_child(fill)
	var cells := []
	for c: Array in COLS:
		var l := _cell("", c[2], 20, UIKit.GREEN if c[1] == "eliminations" else UIKit.WHITE)
		r.add_child(l)
		cells.append(l)
	_rows[e] = cells
	p.custom_minimum_size.y = h
	return p


func _fill() -> void:
	for e: MatchStats.Entry in _rows:
		for i in COLS.size():
			var k: String = COLS[i][1]
			var l: Label = _rows[e][i]
			if k == "accuracy":
				# RAVEN's blades cut, they do not shoot
				l.text = "-" if e.shots == 0 or e.hero_id == "raven" else "%d%%" % roundi(e.accuracy() * 100.0)
			else:
				l.text = str(int(e.get(k)))
	for t: int in _totals:
		(_totals[t] as Label).text = str(game.scores.get(t, 0))
