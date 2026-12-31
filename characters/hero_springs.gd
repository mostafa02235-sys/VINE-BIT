class_name HeroSprings
extends SpringBoneSimulator3D
## Hair, hood, jacket hem, straps and hanging cloth. Each chain is made of extra bones in the hero
## model ("HairF_0", "HairF_1", ...). Runs after animation and reacts to running, jumping,
## landing, turning, dashing and wind. Can be switched off in the graphics settings.

## chain prefix: stiffness, drag, gravity, radius
const KINDS := {
	"Hair": [1.6, 0.42, 0.35, 0.012], "Tail": [0.55, 0.30, 1.4, 0.02], "Jack": [1.3, 0.45, 0.8, 0.02], "Strap": [0.35, 0.28, 2.2, 0.012],
	"Flap": [0.8, 0.40, 1.6, 0.02], "Hood": [2.2, 0.5, 0.3, 0.02], "Tass": [0.5, 0.35, 2.0, 0.025],
}
var _t := 0.0
var _legs := false


func setup(sk: Skeleton3D) -> void:
	var chains: Array = []
	for b in sk.get_bone_count():
		var n := sk.get_bone_name(b)
		if n.ends_with("_0"):
			var base := n.trim_suffix("_0")
			for k: String in KINDS:
				if base.begins_with(k):
					var last := 0
					while sk.find_bone("%s_%d" % [base, last + 1]) >= 0:
						last += 1
					chains.append([n, "%s_%d" % [base, last], KINDS[k], k])
	setting_count = chains.size()
	for i in chains.size():
		var c: Array = chains[i]
		set_root_bone_name(i, c[0])
		set_end_bone_name(i, c[1])
		set_stiffness(i, c[2][0])
		set_drag(i, c[2][1])
		set_gravity(i, c[2][2])
		set_radius(i, c[2][3])
		set_enable_all_child_collisions(i, c[3] in ["Jack", "Strap", "Flap", "Tass", "Tail"])
		_legs = _legs or c[3] in ["Flap", "Tass", "Jack", "Strap"]
	if _legs:
		for side in ["l", "r"]:
			_capsule("thigh_" + side, 0.105, 0.46)
	_capsule("spine_03", 0.15, 0.34)
	active = Settings.get_value("secondary_motion")
	Settings.changed.connect(_on_setting)


func _on_setting(k: String) -> void:
	if k == "secondary_motion":
		active = Settings.get_value(k)
		if active:
			reset()


func _capsule(bone: String, radius: float, height: float) -> void:
	var c := SpringBoneCollisionCapsule3D.new()
	c.radius = radius
	c.height = height
	add_child(c)
	c.bone_name = bone
	c.position_offset = Vector3(0, height * 0.42, 0)


## Light gusts so nothing hangs completely still.
func _process(delta: float) -> void:
	_t += delta
	external_force = Vector3(sin(_t * 0.9) * 0.10 + sin(_t * 2.3) * 0.06, 0, cos(_t * 0.7) * 0.10)
