class_name AIBehaviorTree
extends RefCounted
## Very small behaviour tree: a node is a Callable that returns true when it handled the moment.
## Used for the moment-to-moment order of actions inside a fight.

var root: Callable
var trace := "" ## name of the leaf that ran last, for the debug overlay


func selector(children: Array[Callable]) -> Callable:
	return func() -> bool:
		for c in children:
			if c.call():
				return true
		return false


func sequence(children: Array[Callable]) -> Callable:
	return func() -> bool:
		for c in children:
			if not c.call():
				return false
		return true


func leaf(name: String, action: Callable) -> Callable:
	return func() -> bool:
		if action.call():
			trace = name
			return true
		return false


func run() -> bool:
	trace = ""
	return root.call()
