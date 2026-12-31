class_name HeroFace
extends Node
## Living face: blinking, small eye movements and expressions, driven through blend shapes.

const EXPRESSIONS := ["Smile", "Frown", "BrowUp", "Shout", "Smirk"]

var _skin: MeshInstance3D
var _eyes: MeshInstance3D
var _ids := {}
var _want := {}
var _now := {}
var _hold := 0.0
var _blink := 0.0
var _blink_in := 1.5
var _double := false
var _look := Vector2.ZERO
var _look_to := Vector2.ZERO
var _look_in := 1.0
var focus := Vector2.ZERO ## where the hero wants to look, -1..1; small eye movements are added on top


func setup(skin: MeshInstance3D, eyes: MeshInstance3D) -> void:
	_skin = skin
	_eyes = eyes
	for pair: Array in [[skin, ["Blink"] + EXPRESSIONS], [eyes, ["LookX", "LookY"]]]:
		if pair[0]:
			for n: String in pair[1]:
				_ids[n] = (pair[0] as MeshInstance3D).find_blend_shape_by_name(n)
	for n: String in EXPRESSIONS:
		_want[n] = 0.0
		_now[n] = 0.0
	set_process(skin != null and _ids.get("Blink", -1) >= 0)


## Shows an expression mix for some seconds, then relaxes.
func express(mix: Dictionary, seconds := 1.0) -> void:
	for n: String in EXPRESSIONS:
		_want[n] = mix.get(n, 0.0)
	_hold = seconds


func blink() -> void:
	_blink = 1.0


func _process(delta: float) -> void:
	if not _skin.is_visible_in_tree():
		return
	_blink_in -= delta
	if _blink_in <= 0.0:
		_blink = 1.0
		_double = not _double and randf() < 0.18
		_blink_in = 0.22 if _double else randf_range(2.2, 5.4)
	if _blink > 0.0:
		_blink = maxf(_blink - delta / 0.17, 0.0)
	# closes fast, opens slower
	_put(_skin, "Blink", smoothstep(1.0, 0.72, _blink) * smoothstep(0.0, 0.62, _blink))
	if _hold > 0.0:
		_hold -= delta
		if _hold <= 0.0:
			for n: String in EXPRESSIONS:
				_want[n] = 0.0
	for n: String in EXPRESSIONS:
		if not is_equal_approx(_now[n], _want[n]):
			_now[n] = move_toward(_now[n], _want[n], delta * 6.0)
			_put(_skin, n, _now[n])
	_look_in -= delta
	if _look_in <= 0.0:
		_look_in = randf_range(0.6, 2.4)
		_look_to = Vector2(randf_range(-0.35, 0.35), randf_range(-0.2, 0.2))
	_look = _look.lerp((_look_to + focus).limit_length(1.0), 1.0 - exp(-26.0 * delta))
	if _eyes:
		_put(_eyes, "LookX", _look.x)
		_put(_eyes, "LookY", _look.y)


func _put(m: MeshInstance3D, n: String, v: float) -> void:
	if _ids.get(n, -1) >= 0:
		m.set_blend_shape_value(_ids[n], v)
