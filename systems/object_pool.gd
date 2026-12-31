class_name ObjectPool
extends Node3D
## Fixed-size ring pool. Items implement `is_free()`; when all are busy the oldest one is recycled.

var _items: Array[Node3D] = []
var _next := 0


func fill(count: int, factory: Callable) -> ObjectPool:
	for i in count:
		var n: Node3D = factory.call()
		add_child(n)
		_items.append(n)
	return self


func take() -> Node3D:
	for i in _items.size():
		var n := _items[(_next + i) % _items.size()]
		if n.is_free():
			_next = (_next + i + 1) % _items.size()
			return n
	var old := _items[_next]
	_next = (_next + 1) % _items.size()
	return old
