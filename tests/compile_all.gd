extends Node
## Loads every script so that parse errors fail the build even in rarely used files.
func _ready() -> void:
	var bad := 0
	var todo := ["res://"]
	while not todo.is_empty():
		var d: String = todo.pop_back()
		for f in DirAccess.get_files_at(d):
			if f.ends_with(".gd") and f != "compile_all.gd":
				var s := load(d.path_join(f)) as GDScript
				if s == null or not s.can_instantiate():
					bad += 1
					print("BAD  ", d.path_join(f))
		for sub in DirAccess.get_directories_at(d):
			if not sub.begins_with(".") and sub != "tools":
				todo.append(d.path_join(sub))
	print("COMPILE  %d bad scripts" % bad)
	get_tree().quit(1 if bad else 0)
