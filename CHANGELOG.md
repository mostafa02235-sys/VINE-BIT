# Changelog

## 0.2.0 – Phase 2: four heroes

**Heroes**
- STRIKER: Fire Dash, Ricochet, Overheat and the Shadow Ghost ultimate now work.
- HAWK: energy bow with charge, arrow drop and moving string, Grappling Arrow, Scanner Arrow, High Ground, Perfect Aim.
- NOVA: Pink Blaster, Energy Push, Pink Barrier, Energy Recovery, Absolute Shield.
- RAVEN: three-hit Dual Blades, Blade Rush, Deflect, Warrior Instinct, Phantom Blades.
- New rigged models, weapons, animations, icons and sounds for all of them. Every number is in the hero data files.

**Game**
- HEROES screen: portraits, live 3D preview, stats, difficulty, abilities, Select and Try. The choice is saved.
- Ultimate charge from damage, eliminations and time, with a circular meter.
- HUD that follows the hero, kill feed, low-health and directional damage feedback, optional camera shake.
- Button layout editor: move, resize, opacity, reset.
- Training Ground: hero, recovery and ultimate stations, DPS dummy, shield / headshot / melee / long-range targets,
  grapple towers, robots that approach, attack and respawn, and a training-only options menu.
- First-person arms now play the hero's real draw, slash, reload and ability animations.

**Fixed while testing**
- Projectiles called abilities that no longer existed after a hero switch.
- Piercing projectiles could skip a target.
- Fire Dash slid about 1 m too far.
- Pushed robots walked against the push and hardly moved.
- The bow pose relaxed while the string was still held.
- Buttons in the layout editor showed white squares.
- Lobby idle animations were missing in the exported APK (found by the Android emulator check).

## 0.1.0 – Phase 1

- Animated startup screen with real loading progress.
- 3D lobby: animated city, hero platform, swipe to rotate, zoom, inspection mode, idle emotes.
- Lobby menus: heroes, modes, missions with rewards, updates, notifications, profile, settings.
- STRIKER: rigged hero, 21 animation clips, layered animation tree, 450 HP, 6 / 9 m/s.
- Fire Orbs: 35 damage, 10 shots, 1.8 s recharge, trails, impacts, hit markers, damage numbers.
- Ability framework with Fire Dash, Ricochet Orb and Shadow Ghost slots (locked).
- Third- and first-person cameras with wall avoidance.
- Multi-touch controls, safe-area support, adjustable size and opacity.
- VINE ARENA: 300 x 300 m, seven landmarks, 10 stationary and 5 moving targets.
- Four graphics presets and 13 individual settings, saved on the device.
- Automated playthrough test and GitHub Actions APK build.
