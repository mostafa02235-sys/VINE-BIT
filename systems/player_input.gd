class_name PlayerInput
extends RefCounted
## Device-independent input frame. Touch HUD, keyboard/mouse and (later) network replays all write here.

var move := Vector2.ZERO
var sprint := false
var fire := false
var crouch := false
var look := Vector2.ZERO ## accumulated radians since last consumed
var _jump := false
var _recharge := false
var _swap_view := false
var _abilities := {}


func press_jump() -> void: _jump = true
func press_recharge() -> void: _recharge = true
func press_view() -> void: _swap_view = true
func press_ability(slot: int) -> void: _abilities[slot] = true


func take_jump() -> bool:
	var v := _jump
	_jump = false
	return v


func take_recharge() -> bool:
	var v := _recharge
	_recharge = false
	return v


func take_view() -> bool:
	var v := _swap_view
	_swap_view = false
	return v


func take_ability(slot: int) -> bool:
	return _abilities.erase(slot)


func take_look() -> Vector2:
	var v := look
	look = Vector2.ZERO
	return v


func clear() -> void:
	move = Vector2.ZERO
	sprint = false
	fire = false
	look = Vector2.ZERO
	_jump = false
	_recharge = false
	_swap_view = false
	_abilities.clear()
