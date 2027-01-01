class_name HeroTag
extends Node3D
## Name, BOT badge and health above a hero. Team-mates are always marked; an enemy's tag appears only
## while the player can really see that enemy.

var _hero: Player
var _game: MatchGame
var _name := Label3D.new()
var _bar := HealthBar3D.new()
var _wait := 0.0
var _ally := false


func setup(h: Player, g: MatchGame) -> void:
	_hero = h
	_game = g
	_ally = g.player != null and h.team == g.player.team
	position.y = h.hero.hit_height + 0.55
	_name.font = UIKit.font("bold")
	_name.font_size = 44
	_name.outline_size = 12
	_name.outline_modulate = Color(0, 0.02, 0.03, 0.9)
	_name.text = "%s  [BOT]" % h.display_name
	_name.modulate = g.color_of(h.team).lightened(0.35)
	_name.pixel_size = 0.0045
	_name.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_name.no_depth_test = _ally
	_name.fixed_size = _ally
	if _ally:
		_name.pixel_size = 0.00085
	_name.position.y = 0.24
	add_child(_name)
	add_child(_bar)
	_bar.bind(h.health)
	_wait = randf() * 0.2


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 0.15
	var alive := _hero.health.is_alive()
	if _ally:
		visible = alive
		_bar.visible = alive
		return
	var cam := get_viewport().get_camera_3d()
	if not alive or cam == null or _game.player == null:
		visible = false
		return
	var d := cam.global_position.distance_to(_hero.global_position)
	visible = d < 60.0 and not cam.is_position_behind(_hero.center()) and _game.director.clear_line(cam.global_position, _hero.head_position())
