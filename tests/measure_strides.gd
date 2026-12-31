extends Node
## Prints the ground speed of each locomotion clip: how fast the planted foot slides backwards.

func _ready() -> void:
	var m: Node = load("res://characters/striker/striker.glb").instantiate()
	add_child(m)
	var ap: AnimationPlayer = m.find_children("*", "AnimationPlayer", true, false)[0]
	var sk: Skeleton3D = m.find_children("*", "Skeleton3D", true, false)[0]
	var feet := [sk.find_bone("ball_l"), sk.find_bone("ball_r")]
	for n in ["Walk", "Run", "Sprint", "CrouchWalk"]:
		ap.play(n)
		var length := ap.current_animation_length
		var v: Array[float] = []
		var steps := 120
		var prev := []
		var low := INF
		var samples := []
		for i in steps + 1:
			ap.seek(length * i / steps, true)
			var now := feet.map(func(b: int) -> Vector3: return sk.get_bone_global_pose(b).origin)
			if prev:
				for f in 2:
					samples.append([now[f].y, (prev[f].z - now[f].z) / (length / steps)])
					low = minf(low, now[f].y)
			prev = now
		for s: Array in samples:
			if s[0] < low + 0.025 and s[1] > 0.0:
				v.append(s[1])
		v.sort()
		print("STRIDE %s  length %.2f s  %.2f m/s" % [n, length, v[v.size() / 2]])
	get_tree().quit()
