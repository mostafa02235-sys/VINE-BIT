class_name TrainingGround
extends Node3D
## Training-only layer of VINE ARENA: hero stations, recharge pads, special targets, DPS meter,
## combat robots and the training options. Other game modes simply do not add this node.

const HERO_PADS := {"striker": Vector3(-7.5, 0, 23), "hawk": Vector3(-7.5, 0, 27.5), "nova": Vector3(-7.5, 0, 32), "raven": Vector3(-7.5, 0, 36.5)}
const ULT_PAD := Vector3(7.5, 0, 24)
const HEAL_PAD := Vector3(7.5, 0, 29)
const DPS_SPOT := Vector3(8.5, 0, 36)
const ENEMY_SPOTS := [[Vector3(-33, 0, 36), false], [Vector3(-26, 0, 42), true]]
const MAX_ENEMIES := 8

var arena: Node3D
var player: Player
var hud: GameHud
var options := {"infinite_health": false, "infinite_ammo": false, "instant_ultimate": false, "no_cooldowns": false}
var dps_target: TrainingTarget
var dps := 0.0
const PAD_HOLD := 0.35
var _pad_time := 0.0
var _clock := 0.0 ## game time, so pausing does not dilute the DPS value
var dps_total := 0.0
var _hits: Array = []
var _dps_label: Label3D
var _on_pad := ""
var _heal_tick := 0.0
var _pad_fx := 0.0
var _enemies: Array[TrainingEnemy] = []


func setup(owner_arena: Node3D, p: Player, h: GameHud) -> void:
	arena = owner_arena
	player = p
	hud = h
	hud.training = self


func _ready() -> void:
	for id: String in HERO_PADS:
		var hero := HeroRegistry.hero(id)
		var s := _station(HERO_PADS[id], hero.accent, hero.display_name)
		var face := Sprite3D.new()
		face.texture = hero.portrait
		face.pixel_size = 0.0026
		face.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		face.modulate = Color(1, 1, 1, 0.92)
		face.position.y = 1.55
		s.add_child(face)
	_symbol(_station(ULT_PAD, UIKit.GOLD, "Ultimate charge"), "ghost", UIKit.GOLD)
	_symbol(_station(HEAL_PAD, Color("4dff7c"), "Recovery"), "plus", Color("4dff7c"))
	_build_targets()
	for e: Array in ENEMY_SPOTS:
		spawn_enemy(e[0], e[1])
	player.dealt.connect(_on_dealt)
	player.respawned.connect(apply_options)
	player.hero_changed.connect(func(_h: HeroData) -> void: apply_options())
	apply_options()


func _ground(p: Vector3) -> Vector3:
	return Vector3(p.x, arena.height_at(p.x, p.z) + p.y, p.z)


func _station(at: Vector3, color: Color, text: String) -> Node3D:
	var n := Node3D.new()
	n.position = _ground(at)
	add_child(n)
	n.add_child(MaterialLibrary.instance("station_pad"))
	var t := TorusMesh.new()
	t.inner_radius = 1.16
	t.outer_radius = 1.30
	t.rings = 48
	t.ring_segments = 6
	t.material = MaterialLibrary.glow(color, 2.0)
	var r := MeshInstance3D.new()
	r.mesh = t
	r.position.y = 0.15
	r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(r)
	var l := _label(text, color)
	l.position.y = 2.45
	n.add_child(l)
	return n


func _symbol(n: Node3D, icon: String, color: Color) -> void:
	var s := Sprite3D.new()
	s.texture = UIKit.icon(icon)
	s.pixel_size = 0.0068
	s.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	s.modulate = color
	s.position.y = 1.45
	n.add_child(s)


func _label(text: String, color := Color.WHITE) -> Label3D:
	var l := Label3D.new()
	l.text = Localization.t(text)
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.font = UIKit.font("bold")
	l.font_size = 64
	l.outline_size = 16
	l.outline_modulate = Color(0, 0.04, 0.02, 0.9)
	l.modulate = color.lightened(0.35)
	l.pixel_size = 0.0052
	l.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	l.visibility_range_end = 60.0
	return l


func _target(at: Vector3, cfg := {}, to := Vector3.INF) -> TrainingTarget:
	var t := TrainingTarget.new()
	var b := _ground(to) if to != Vector3.INF else Vector3.INF
	t.setup(_ground(at), b, arena.height_at)
	for k: String in cfg:
		if k != "label":
			t.set(k, cfg[k])
	t.add_to_group("training_extra")
	t.target_eliminated.connect(arena._on_target_eliminated)
	add_child(t)
	if cfg.has("label"):
		var l := _label(cfg.label)
		l.position.y = 2.85
		t.add_child(l)
	return t


func _build_targets() -> void:
	dps_target = _target(DPS_SPOT, {"endless": true, "display_name": "DPS dummy"})
	_dps_label = _label("DPS 0", UIKit.GOLD)
	_dps_label.position = _ground(DPS_SPOT) + Vector3.UP * 3.0
	add_child(_dps_label)
	# shield test, next to the shooting range lanes
	for x in [-70.0, -45.0]:
		_target(Vector3(x, 0, 48), {"shield": 150.0, "label": "150 shield", "display_name": "Shield target"})
	# melee circle
	for i in 3:
		var a := i * TAU / 3.0 + 0.5
		_target(Vector3(-28 + cos(a) * 3.2, 0, 38 + sin(a) * 3.2), {"hp": 260.0, "display_name": "Melee dummy"})
	# archery range behind the Training Centre: 20 m to 90 m
	for d: Array in [[20.0, true], [40.0, true], [60.0, false], [90.0, false]]:
		_target(Vector3(-46 + d[0], 0, -98 + (3.0 if d[1] else -2.0)), {"head_only": d[1], "label": Localization.f("%d m – head only" if d[1] else "%d m", d[0]), "display_name": "Archery target"})
	_target(Vector3(4, 0, -104), {"display_name": "Archery mover"}, Vector3(4, 0, -92))


# ------------------------------------------------------------------ robots
func spawn_enemy(at := Vector3.INF, shoots := false) -> TrainingEnemy:
	_enemies = _enemies.filter(func(e: TrainingEnemy) -> bool: return is_instance_valid(e) and not e.is_queued_for_deletion())
	if _enemies.size() >= MAX_ENEMIES:
		return null
	if at == Vector3.INF:
		at = player.global_position + player.flat_aim() * 9.0
		at = Vector3(clampf(at.x, -130, 130), 0, clampf(at.z, -130, 130))
		shoots = _enemies.size() % 2 == 1
	var e := TrainingEnemy.new()
	e.setup(_ground(at) + Vector3.UP * 0.4, player, shoots)
	e.enemy_eliminated.connect(func(x: TrainingEnemy) -> void: arena.on_enemy_eliminated(x))
	add_child(e)
	_enemies.append(e)
	Effects.instance.burst(e.center(), Color(0.2, 1, 0.45), 1.4)
	return e


func enemy_count() -> int:
	return _enemies.filter(func(e: TrainingEnemy) -> bool: return is_instance_valid(e) and not e.is_queued_for_deletion()).size()


func clear_enemies() -> void:
	for e in _enemies:
		if is_instance_valid(e):
			e.respawns = false
			e.queue_free()
	_enemies.clear()


# ------------------------------------------------------------------ options
func set_option(key: String, on: bool) -> void:
	options[key] = on
	apply_options()


func apply_options() -> void:
	player.health.infinite = options.infinite_health
	player.cheats.infinite_ammo = options.infinite_ammo
	player.cheats.instant_ultimate = options.instant_ultimate
	player.cheats.no_cooldowns = options.no_cooldowns


func switch_hero(id: String) -> void:
	if player.hero.id == id or not player.health.is_alive():
		return
	var data := HeroRegistry.hero(id)
	player.equip(data)
	GameState.select_hero(id)
	Sfx.play("ui_play", -4)
	Effects.instance.burst(player.center(), data.accent, 2.0)
	Effects.instance.ring(player.global_position, data.accent, 3.0, 0.4)


func reset_session() -> void:
	for k: String in options:
		options[k] = false
	clear_enemies()
	for e: Array in ENEMY_SPOTS:
		spawn_enemy(e[0], e[1])
	_hits.clear()
	dps_total = 0.0
	arena.eliminations = 0
	hud.reset_stats()
	player.respawn()
	apply_options()


# ------------------------------------------------------------------ stations and DPS
func _physics_process(delta: float) -> void:
	_clock += delta
	if not player.health.is_alive():
		return
	var here := ""
	for id: String in HERO_PADS:
		if _near(HERO_PADS[id]):
			here = id
	if here != _on_pad:
		_on_pad = here
		_pad_time = 0.0
	# stand still for a moment: running or dashing across a station changes nothing
	if here != "" and _pad_time < PAD_HOLD:
		_pad_time = _pad_time + delta if Vector2(player.velocity.x, player.velocity.z).length() < 2.0 else 0.0
		if _pad_time >= PAD_HOLD:
			switch_hero(here)
	if _near(ULT_PAD):
		player.ultimate.add(35.0 * delta)
	_pad_fx -= delta
	if _pad_fx <= 0.0:
		_pad_fx = 0.5
		if _near(HEAL_PAD):
			Effects.instance.motes(player.global_position, Combat.COLOR_HEAL, 1.0)
		elif _near(ULT_PAD) and not player.ultimate.is_ready():
			Effects.instance.motes(player.global_position, UIKit.GOLD, 1.0)
	if _near(HEAL_PAD) and player.health.health < player.health.max_health:
		_heal_tick += player.health.heal(150.0 * delta)
		if _heal_tick >= 50.0:
			Effects.instance.number(player.center() + Vector3.UP * 0.9, "+%d" % roundi(_heal_tick), Combat.COLOR_HEAL, false)
			Sfx.play("heal", -10)
			_heal_tick = 0.0


func _near(p: Vector3) -> bool:
	var d := player.global_position - p
	return Vector2(d.x, d.z).length() < 1.35


func _on_dealt(amount: float, target: Node3D, _elim: bool, _crit: bool) -> void:
	if target == dps_target:
		var now := _clock
		if not _hits.is_empty() and now - _hits[-1][0] > 4.0:
			_hits.clear()
			dps_total = 0.0
		_hits.append([now, amount])
		dps_total += amount


func _process(_delta: float) -> void:
	var now := _clock
	if _hits.size() > 1:
		# average over the current burst, at most the last five seconds
		while _hits.size() > 1 and _hits[-1][0] - _hits[0][0] > 5.0:
			_hits.pop_front()
		var span: float = _hits[-1][0] - _hits[0][0]
		var sum := 0.0
		for i in range(1, _hits.size()):
			sum += _hits[i][1]
		dps = sum / span if span > 0.05 else 0.0
	_dps_label.text = Localization.f("DPS %d\nTotal %d", [roundi(dps), roundi(dps_total)])
	_dps_label.modulate = UIKit.GOLD if _hits.is_empty() or now - _hits[-1][0] < 1.0 else Color(0.85, 0.85, 0.8)
