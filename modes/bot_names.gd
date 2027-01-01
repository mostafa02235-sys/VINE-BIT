class_name BotNames
## Invented call signs for bots. They always carry a BOT badge and never pretend to be online players.

const POOL := [
	"Vortex", "Zynex", "Echo", "NightPulse", "ZeroRush", "Kairo", "NeonFox", "FrostByte", "ShadowMint", "Xander",
	"Orbit", "Blaze", "Crimson", "Phantom", "PixelStorm", "Quill", "Rookshot", "Lumen", "Tidewire", "Marrow",
	"Sable", "Juniper9", "Hexley", "Mosswing", "Driftkey", "Copperjay", "Volta", "Nimbus4", "Static", "Brisk",
	"Ozora", "Tamsin", "Wren", "Glasshawk", "Halcyon", "Ironpetal", "Jett0", "Kestral", "Lowtide", "Mirage7",
	"Nettle", "Ochre", "Pylon", "Quasar", "Rivet", "Saffra", "Thistle", "Umbra", "Vesper", "Wispr",
	"Yarrow", "Zephyr", "Anvilo", "Bramble", "Cinderkid", "Dynamo", "Emberly", "Fathom", "Gritstone", "Hollowpoint",
	"Inkwell", "Jackdaw", "Kiteline", "Larkspur", "Magnetar", "Nocturn", "Overclock", "Parallax", "Quickmoss", "Redshift",
	"Skylark", "Tangent", "Undertow", "Velvet8", "Wildcard", "Xylo", "Yonder", "Zigzag", "Afterglow", "Bitrot",
	"Coldsnap", "Deadpan", "Eastwind", "Flicker", "Gearbox", "Hushpuppy", "Icarus2", "Jigsaw", "Knockout", "Longshot",
	"Moonrake", "Nullset", "Outlier", "Papercut", "Quartz", "Rampart", "Snowdrift", "Turnkey", "Uplink", "Voidling",
	"Warpath", "Xenon", "Yellowjack", "Zenith", "Ashfall", "Bluejay", "Catalyst", "Dustdevil", "Evermore", "Firefly",
	"Ghostpine", "Helix", "Ivory", "Junkyard", "Kindling", "Loosewire", "Monsoon", "Nightcap", "Oxbow", "Pinwheel",
]


static func pick(count: int, rng: RandomNumberGenerator, taken: Array = []) -> Array:
	var left := POOL.filter(func(n: String) -> bool: return not taken.any(func(t: String) -> bool: return t.to_lower() == n.to_lower()))
	var out := []
	for i in count:
		out.append(left.pop_at(rng.randi() % left.size()))
	return out
