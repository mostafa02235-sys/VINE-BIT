class_name SceneAssets
extends RefCounted
## Streams the resources a scene needs, one per frame, on the main thread.
## Deliberately not threaded: on Vulkan, Godot 4.6 can deadlock when a loader thread compiles
## shaders while the main thread renders (seen on Linux and on Android).

const LISTS := {
	"res://scenes/lobby.tscn": [
		"res://characters/heroes/striker.tres",
		"res://characters/heroes/hawk.tres",
		"res://characters/heroes/nova.tres",
		"res://characters/heroes/raven.tres",
		"res://environments/models/lobby_platform.glb",
		"res://environments/models/city_tower_0.glb",
		"res://environments/models/city_tower_1.glb",
		"res://environments/models/city_tower_2.glb",
		"res://environments/models/city_tower_3.glb",
		"res://environments/models/vine_spire.glb",
		"res://environments/models/hover_car.glb",
		"res://textures/env/panel_albedo.png",
		"res://textures/env/panel_normal.png",
		"res://textures/env/concrete_albedo.png",
		"res://textures/env/concrete_normal.png",
		"res://textures/env/metal_albedo.png",
		"res://textures/env/metal_normal.png",
		"res://textures/env/dirt_albedo.png",
		"res://textures/env/bark_albedo.png",
		"res://textures/env/fx_soft.png",
		"res://textures/env/fx_smoke.png",
		"res://textures/env/fx_ring.png",
		"res://textures/env/clouds.png",
		"res://textures/env/facade_albedo.png",
		"res://textures/env/facade_emission.png",
		"res://environments/shaders/night_sky.gdshader",
		"res://environments/shaders/orb.gdshader",
		"res://environments/shaders/cloth.gdshader",
	],
	"res://scenes/vine_arena.tscn": [
		"res://characters/heroes/striker.tres",
		"res://characters/heroes/hawk.tres",
		"res://characters/heroes/nova.tres",
		"res://characters/heroes/raven.tres",
		"res://environments/models/training_centre.glb",
		"res://environments/models/hangar.glb",
		"res://environments/models/sky_deck.glb",
		"res://environments/models/lab.glb",
		"res://environments/models/range.glb",
		"res://environments/models/lookout.glb",
		"res://environments/models/vine_spire.glb",
		"res://environments/models/container.glb",
		"res://environments/models/container_open.glb",
		"res://environments/models/barrier.glb",
		"res://environments/models/cover_wall.glb",
		"res://environments/models/crate.glb",
		"res://environments/models/street_lamp.glb",
		"res://environments/models/fence_post.glb",
		"res://environments/models/tree_a.glb",
		"res://environments/models/tree_b.glb",
		"res://environments/models/tree_c.glb",
		"res://environments/models/bush.glb",
		"res://environments/models/rock_a.glb",
		"res://environments/models/rock_b.glb",
		"res://environments/models/rock_c.glb",
		"res://environments/models/target_bot.glb",
		"res://environments/models/station_pad.glb",
		"res://environments/models/grapple_tower_a.glb",
		"res://environments/models/grapple_tower_b.glb",
		"res://textures/env/panel_albedo.png",
		"res://textures/env/panel_normal.png",
		"res://textures/env/concrete_albedo.png",
		"res://textures/env/concrete_normal.png",
		"res://textures/env/metal_albedo.png",
		"res://textures/env/metal_normal.png",
		"res://textures/env/dirt_albedo.png",
		"res://textures/env/bark_albedo.png",
		"res://textures/env/fx_soft.png",
		"res://textures/env/fx_smoke.png",
		"res://textures/env/fx_ring.png",
		"res://textures/env/clouds.png",
		"res://textures/env/grass_albedo.png",
		"res://textures/env/rock_albedo.png",
		"res://textures/env/rock_normal.png",
		"res://textures/env/asphalt_albedo.png",
		"res://textures/env/noise.png",
		"res://textures/env/leaves.png",
		"res://textures/env/grass_blades.png",
		"res://maps/vine_arena/splat.png",
		"res://environments/shaders/foliage.gdshader",
		"res://environments/shaders/grass.gdshader",
		"res://environments/shaders/terrain.gdshader",
		"res://environments/shaders/water.gdshader",
		"res://environments/shaders/energy_fence.gdshader",
		"res://environments/shaders/orb.gdshader",
		"res://environments/shaders/day_sky.gdshader",
		"res://environments/shaders/health_bar.gdshader",
		"res://environments/shaders/energy_wall.gdshader",
		"res://environments/shaders/shield_dome.gdshader",
		"res://environments/shaders/shadow_form.gdshader",
		"res://environments/shaders/reveal.gdshader",
		"res://environments/shaders/cloth.gdshader",
	],
}

var _paths: Array
var _held: Array[Resource] = []
var _i := 0


func _init(scene_path: String) -> void:
	_paths = LISTS.get(scene_path, []) + [scene_path]


## Loads the next resource. Returns true when everything is in memory.
func step() -> bool:
	if _i < _paths.size():
		_held.append(load(_paths[_i]))
		_i += 1
	return _i >= _paths.size()


func progress() -> float:
	return float(_i) / _paths.size()


func scene() -> PackedScene:
	return _held[-1] as PackedScene
