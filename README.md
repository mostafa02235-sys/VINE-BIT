# VINE BIT

An original 3D hero shooter and battle royale for Android, built with Godot 4 and GDScript.
**Phase 1** is an offline, playable foundation: animated startup, 3D lobby, the hero STRIKER and the
VINE ARENA training ground.

## Get the APK

1. Open the **Actions** tab and pick the newest green **Build Android APK** run (sign in to GitHub first).
2. Under **Artifacts**, download `VINE-BIT.apk`.
3. Open it on your phone and allow installs from that source.

Package: `com.vinebit.game` · Android 7.0 or newer · landscape · debug-signed.

## Controls

| Action | Touch | Keyboard (desktop testing) |
|---|---|---|
| Move | Left side of the screen | WASD |
| Sprint | Push the stick past its edge, or the arrows button | Shift |
| Look | Drag the right side | Drag with the mouse |
| Attack | Hold the orb button, drag it to aim | F |
| Jump / crouch / recharge | Buttons | Space / C / R |
| First / third person | Eye button | V |

## Project layout

| Folder | Contents |
|---|---|
| `scenes/` | Startup, lobby and arena entry scenes |
| `systems/` | Profile, scene loading, audio, health, pooling, input, hero registry |
| `settings/` | Settings autoload and quality presets |
| `abilities/` | Ability base class, ability system, Fire Orbs, locked ability slots |
| `characters/` | Hero model, animation tree, player controller, cameras, hero data |
| `maps/` | Lobby stage, VINE ARENA builder and layout, training targets |
| `effects/` | Pooled projectiles, impacts, damage numbers |
| `environments/`, `materials/`, `textures/`, `audio/`, `ui/` | Art, shaders, sound, interface |
| `tools/` | Python/Blender scripts that generate the art. Not shipped in the APK |
| `tests/` | Automated playthrough and capture tools. Not shipped in the APK |

## Adding a hero

Create a `HeroData` resource in `characters/heroes/`, register it in `systems/hero_registry.gd`, and write
one `Ability` subclass per ability. Movement, HUD buttons, cooldowns and menus read from the data.

## Run and test

Open the folder in Godot 4.6.3. The automated playthrough drives the real game with simulated touches:

```
godot --headless --path . res://tests/smoke_test.tscn
```

Every push to `main` runs that test, exports the APK, verifies its signature and package ID, then installs a
test build on an Android emulator, starts it, moves and shoots by touch, and saves the rendered frames.

## Known issues

- Not yet tested on a physical phone. FPS, heat and battery use are unmeasured.
- In the Android emulator, 3D textures look paler than on desktop. Needs a check on a real phone.
- Android frame pacing is switched off (`project.godot`): with it on, the game froze in the emulator.
- Scene assets load on the main thread on purpose (`systems/scene_assets.gd`): threaded loading froze Vulkan.
- Strafing turns the hips over the forward run; there are no dedicated strafe clips yet.
- Interiors use sky light only, so they look flat.

## Signing

The debug key is created on GitHub's servers and kept in the Actions cache; it is never committed. If the
cache expires (about 7 days without a build) a new key is made, and you must uninstall the old build before
installing the new one. A release key stored as a repository secret is planned before any store release.
