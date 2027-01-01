# Changelog

## 0.4.0 – Phase 4: Play VS Bots

**Matches**
- New mode PLAY VS BOTS in the lobby: 1v1, 2v2, 3v3, 4v4, 5v5 and Free For All on VINE ARENA, completely offline.
- Options: number of friendly and enemy bots, five levels, personalities, allowed heroes, random hero, length, elimination
  limit, respawn time, time of day, friendly fire, unlimited ultimates for practice. They are remembered.
- Team introduction, countdown, protected respawns away from enemies, live scoreboard, kill feed, animated results with
  MVP and awards, Play Again, and a history of the last 30 matches in the profile.
- Team commands: nine calls plus a marker on the spot under the crosshair. Bots answer and act on them.
- Optional adaptive level that follows your form between matches, at most one level up or down.

**Bots**
- They play the same heroes with the same health, damage, cooldowns and ultimate charge as you.
- They see with a limited view and a reaction time, hear steps, shots and abilities, remember and forget.
- They aim like people: turn at a limited speed, lead moving targets, and miss at every level.
- They use stairs, roofs, bridges, jumps and drops, get themselves unstuck, take cover, peek, reload behind cover, retreat,
  flank, search and help each other. Each hero has its own way to fight and its own rules for the ultimate.
- 120 original names, each with a generated emblem and a BOT badge. Seven personalities.
- Debug overlay (Settings > Controls), off by default.

**Changed**
- Damage rules know teams: no friendly fire unless it is switched on, shields protect their team.
- Other heroes' steps, shots and abilities are heard from where they are.
- Distant heroes use simpler animation. The PLAY button opens the last mode used.

**Fixed while testing**
- Bots could recognise an enemy faster than their level allows when an enemy stepped into view between two looks.
- Bots shuffled for ever in front of an obstacle that the navigation does not know; they now find a way round it.
- Winning the match with RAVEN's Blade Rush ended the match in the middle of the strike and caused a script error.

## 0.3.0 – Phase 3: The Visual Update

**Heroes**
- STRIKER rebuilt from scratch; HAWK, NOVA and RAVEN rebuilt around their old outlines. New clothing layers, straps,
  buckles, hair, faces, normal maps, wear and glowing channels that pulse.
- Faces blink, look around and change expression. Hair, straps, hoods and cloth swing with the movement (can be turned off).
- Feet follow slopes and stairs, the head turns with the aim, the body leans into turns. New sprint slide, heavy landing,
  turning on the spot and idle variations. Heroes dissolve when eliminated and form again on respawn.

**Ultimates and effects**
- All four ultimates have new openings, afterimages, lightning, particles and an optional short camera move.
- NOVA's dome shows hexagons, ripples where it is hit and cracks as it weakens. Perfect Aim has a new targeting display.
- Impacts depend on the surface: metal, concrete, grass, dirt, water. Marks fade away.

**World**
- VINE ARENA: detailed building fronts, roofs and furnished rooms, pavements, bridge, pines, cliffs, flowers, signs,
  holographic boards, training equipment, lights indoors and out.
- New sky with moving clouds and mountains, new water with depth and foam, and four times of day.
- Lobby: rooftop headquarters over the city with adverts, searchlights and traffic. Double tap resets the view, tap for
  a move, weapon view, entrance effect; the hero looks at you.

**Interface**
- New look for every menu, a loading screen, and Arabic with right-to-left menus.
- 36 options in six pages, Low to Ultra plus Custom, frame limits up to what the screen supports, dynamic resolution,
  comfort options and a performance overlay.
- Camera: shoulder side, distance, separate first-person field of view, softer landings, heroes fade when they block the view.

**Fixed while testing**
- Loading the new hero shaders could lock up on machines with two processor cores.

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
