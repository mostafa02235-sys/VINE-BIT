class_name NoiseBus
## Every sound that gives a position away passes through here: steps, shots, reloads, abilities,
## impacts. Bots listen; nothing happens when no director is running.

static var listener: Object ## AIDirector


static func report(source: Node3D, at: Vector3, kind: String, radius: float) -> void:
	if is_instance_valid(listener):
		listener.on_noise(source, at, kind, radius)
