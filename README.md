# VINE BIT

An original 3D hero shooter and battle royale for Android, built with Godot 4 and GDScript.
Version **0.3.0** (The Visual Update) plays offline in English and Arabic: 3D lobby, four complete heroes, the VINE ARENA
with four times of day and a training ground with robots. Style guide: [docs/ART_DIRECTION.md](docs/ART_DIRECTION.md).

| Hero | Role | Health | Primary | Abilities | Ultimate |
|---|---|---|---|---|---|
| STRIKER | Damage | 450 | Fireball, 35 | Fire Dash, Ricochet | Shadow Ghost |
| HAWK | Marksman | 380 | Energy Bow, 40–100 | Grappling Arrow, Scanner Arrow | Perfect Aim |
| NOVA | Defensive Damage | 750 | Pink Blaster, 30 | Energy Push, Pink Barrier | Absolute Shield |
| RAVEN | Melee Tank | 850 | Dual Blades, 55 / 65 / 100 | Blade Rush, Deflect | Phantom Blades |

## Get the APK

1. Open the **Actions** tab and pick the newest green **Build Android APK** run (sign in to GitHub first).
2. Under **Artifacts**, download `VINE-BIT-v0.3.0.apk`.
3. Open it on your phone and allow installs from that source.

Package: `com.vinebit.game` · Android 7.0 or newer · landscape · debug-signed.

## Controls

| Action | Touch | Keyboard (desktop testing) |
|---|---|---|
| Move | Left side of the screen | WASD |
| Sprint | Push the stick past its edge, or the arrows button | Shift |
| Look | Drag the right side | Drag with the mouse |
| Attack | Hold the big button, drag it to aim (HAWK: hold to draw, let go to shoot) | F |
| Jump / crouch / recharge | Buttons | Space / C / R |
| Slide | Crouch while sprinting | C |
| First / third person | Eye button | V |
| Abilities, ultimate | Round buttons beside attack | Q, E, X |
| Training options | Target button, top right | T |

## Project layout

| Folder | Contents |
|---|---|
| `scenes/` | Startup, lobby and arena entry scenes |
| `systems/` | Profile, scene loading, audio, health, pooling, input, hero registry |
| `settings/` | Settings autoload and quality presets |
| `abilities/` | Ability base class, ability system, every primary, ability, passive and ultimate |
| `characters/` | Hero model, animation tree, player controller, cameras, hero data |
| `maps/` | Lobby stage, VINE ARENA builder and layout, training targets |
| `effects/` | Pooled projectiles, impacts, damage numbers |
| `environments/`, `materials/`, `textures/`, `audio/`, `ui/` | Art, shaders, sound, interface |
| `docs/` | Art direction guide |
| `tools/` | Python/Blender scripts that generate the art. Not shipped in the APK |
| `tests/` | Automated playthrough and capture tools. Not shipped in the APK |

## Adding a hero

Add an entry to `tools/make_heroes.py` (it writes the `HeroData` resource in `characters/heroes/`), register it in
`systems/hero_registry.gd`, and write one `Ability` subclass per new ability. Movement, HUD, cooldowns, menus and
training stations read from the data. Models are built by `tools/blender/build_heroes.py`.

## Run and test

Open the folder in Godot 4.6.3. The automated playthrough drives the real game with simulated touches:

```
godot --headless --path . res://tests/smoke_test.tscn
godot --headless --path . --fixed-fps 60 res://tests/hero_test.tscn
godot --headless --path . --fixed-fps 60 res://tests/visual_test.tscn
```

`hero_test` checks each hero's numbers, abilities, passive, ultimate, switching and clean-up. `visual_test`
checks models, faces, cameras, every graphics option, times of day, Arabic and repeated scene changes. Every push to
`main` runs all three, exports the APK, verifies its signature and package ID, then installs a
test build on an Android emulator, starts it, moves and shoots by touch, and saves the rendered frames.

## Known issues

- Not yet tested on a physical phone. FPS, heat and battery use are unmeasured.
- In the Android emulator, 3D textures look paler than on desktop. The same exported textures look right on a desktop
  renderer, which points to the emulator; it still needs a check on a real phone.
- Android frame pacing is switched off (`project.godot`): with it on, the game froze in the emulator.
- Scene assets load on the main thread on purpose (`systems/scene_assets.gd`): threaded loading froze Vulkan.
- The worker pool is fixed at eight threads (`project.godot`): with two, Godot 4.6 can lock up while compiling hero shaders.
- NOVA's shield protects teammates in the rules and in the tests, but there are no teammates to play with yet (offline).
- Strafing turns the hips over the forward run; there are no dedicated strafe clips yet.
- Heroes are complete rebuilds on public-domain bodies; clothing is a skinned mesh plus spring bones, not cloth simulation.
- Sword and bow hands follow the animation; there is no separate hand IK.
- Motion blur and screen-space reflections are not offered: Godot's mobile renderer does not support them.

## Signing

The debug key is created on GitHub's servers and kept in the Actions cache; it is never committed. If the
cache expires (about 7 days without a build) a new key is made, and you must uninstall the old build before
installing the new one. A release key stored as a repository secret is planned before any store release.
