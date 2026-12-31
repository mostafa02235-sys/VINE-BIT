class_name TrainingMenu
extends ColorRect
## Training-only options: instant hero switch, cheats, robots, session reset.

signal closed

const TOGGLES := [["infinite_health", "Infinite health"], ["infinite_ammo", "Infinite ammunition"], ["instant_ultimate", "Instant ultimate"], ["no_cooldowns", "No cooldowns"]]
var training: TrainingGround
var _count: Label


func _ready() -> void:
	color = Color(0.028, 0.034, 0.048, 0.84)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	v.offset_left = -470
	v.offset_right = 470
	v.grow_vertical = Control.GROW_DIRECTION_BOTH
	v.add_theme_constant_override("separation", 13)
	add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	var t := UIKit.label("TRAINING", 46, UIKit.WHITE, true)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	var x := UIKit.button("Back to training", "play", true, 24, Vector2(260, 60))
	x.name = "CloseTraining"
	x.pressed.connect(closed.emit)
	head.add_child(x)
	var heroes := HBoxContainer.new()
	heroes.add_theme_constant_override("separation", 12)
	v.add_child(heroes)
	for id: String in HeroRegistry.HEROES:
		var h := HeroRegistry.hero(id)
		var b := HeroCard.new()
		b.setup(h, training.player.hero.id == id, 132)
		b.name = "Train_" + id
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func() -> void:
			training.switch_hero(id)
			closed.emit())
		heroes.add_child(b)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 10)
	v.add_child(grid)
	for o: Array in TOGGLES:
		var b := UIKit.button("", "", false, 24, Vector2(463, 56))
		b.name = o[0]
		var refresh := func() -> void: b.text = "%s:  %s" % [Localization.t(o[1]), Localization.t("On" if training.options[o[0]] else "Off")]
		b.pressed.connect(func() -> void:
			training.set_option(o[0], not training.options[o[0]])
			_tint(b, training.options[o[0]])
			refresh.call())
		refresh.call()
		_tint(b, training.options[o[0]])
		grid.add_child(b)
	var sky := HBoxContainer.new()
	sky.add_theme_constant_override("separation", 14)
	v.add_child(sky)
	var st := UIKit.label("Time of day", 24)
	st.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sky.add_child(st)
	var seg := Segmented.new().setup(Settings.TIMES, 150, 50)
	seg.name = "TimeOfDay"
	seg.picked.connect(func(i: int) -> void:
		Settings.set_value("time_of_day", i)
		seg.mark(i))
	seg.mark(Settings.get_value("time_of_day"))
	sky.add_child(seg)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)
	for a: Array in [["Spawn enemy", "plus", "SpawnEnemy", func() -> void: training.spawn_enemy()], ["Clear enemies", "close", "ClearEnemies", func() -> void: training.clear_enemies()], ["Reset session", "recharge", "ResetSession", func() -> void:
			training.reset_session()
			closed.emit()]]:
		var b := UIKit.button(a[0], a[1], false, 23, Vector2(0, 58))
		b.name = a[2]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(a[3])
		row.add_child(b)
	_count = UIKit.label("", 21, UIKit.MUTED)
	_count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(_count)


func _tint(b: Button, on: bool) -> void:
	for c in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(c, UIKit.GREEN if on else UIKit.WHITE)


func _process(_d: float) -> void:
	_count.text = Localization.f("%d of %d robots", [training.enemy_count(), TrainingGround.MAX_ENEMIES])
