class_name MatchHistory
## The last 30 offline matches, stored on the phone only.

const PATH := "user://matches.json"
const KEEP := 30


static func load_all() -> Array:
	if not FileAccess.file_exists(PATH):
		return []
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return v if v is Array else []


static func add(entry: Dictionary) -> void:
	var all := load_all()
	all.push_front(entry)
	all.resize(mini(all.size(), KEEP))
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(all))
