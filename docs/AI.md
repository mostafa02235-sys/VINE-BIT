# Bots

Everything runs on the phone. No server, no cloud service, no recorded matches.

## How a bot works

`AIController` owns one bot. It presses the same buttons as a player (`PlayerInput`); the hero behind it is an ordinary
`Player` with the same health, damage, cooldowns and ultimate charge.

| Part | Job |
|---|---|
| `ai_perception` | Ten looks per second: distance, view angle, clear line, then the level's reaction time. Hearing with a rough position |
| `ai_memory` | Last seen place and direction, sounds, hits, searched places. Forgets after 4–12 s |
| `ai_threat_assessment`, `ai_target_selection` | How dangerous is this, and whom to fight |
| `ai_controller` | Chooses a goal by score: advance, investigate, engage, cover, hunt, retreat, support, reposition, regroup, order |
| `ai_combat`, `ai_behavior_tree` | Inside a fight: distance, strafing, peeking, flanking, reloading, trigger |
| `ai_aim` | Limited turning speed, error that settles, lead and drop |
| `ai_navigation`, `ai_cover_system` | Routes, jumps and drops, getting unstuck; rated cover |
| `ai_ability_controller`, `strategies/` | When each hero spends abilities and the ultimate |
| `ai_team_coordinator` | Called-out sightings, focus, roles, spacing, the player's orders |
| `ai_director` | Budget per physics tick: 4 decisions, 2 routes, 44 sight lines |

Levels change reaction (Easy 700–1000 ms … Nightmare 140–240 ms), aim, turning speed, mistakes, memory and use of cover.
They never change health, damage, cooldowns or what a bot may know. `tests/match_test.gd` checks that a silent enemy
behind a building or behind the bot's back stays unknown and that a lost enemy is not tracked through walls.

Navigation data (`navmesh.res`, `tactics.json`) is baked by `tools/bake_navigation.tscn`: 9,867 polygons, 33 jumps and drops,
877 cover spots, 40 vantage points, 510 spawn places, all 15 areas reachable.

## Measured results

Bots against bots, `tests/bot_sim.tscn`, without graphics, on a desktop-class server with two cores. These are **not** phone
measurements. Few matches per line: read them as tendencies.

**Does a higher level win?** 5v5, four matches of 4 minutes each.

| Match | Won | Eliminations |
|---|---|---|
| Normal against Easy | 4 of 4 | 145 : 81 |
| Hard against Normal | 4 of 4 | 122 : 100 |
| Expert against Hard | 3 of 4 | 109 : 101 |
| Nightmare against Expert | 2 of 4 | 97 : 97 |

Above Hard the difference between bots is small; in the aiming test most weapons and distances still improve with each level.

**Heroes**, 5v5 on all five levels, 75 minutes of play. K/D is eliminations per defeat.

| Hero | K/D | Damage per minute | Accuracy |
|---|---|---|---|
| RAVEN | 1.61 | 1395–1808 | blades |
| NOVA | 0.73 | 709–844 | 21–27% |
| HAWK | 0.73 | 530–652 | 11–22% |
| STRIKER | 0.67 | 631–787 | 19–22% |

Same line-up on both sides, 14 matches on Hard: 6 : 8 wins, 367 : 385 eliminations, so neither side of the map or team slot
is favoured.

Duels on Hard, three matches per side: HAWK beat STRIKER 5 of 6, RAVEN beat NOVA 5 of 6.

**Balance problems found, statistics not changed**
- RAVEN is much the strongest in the hands of bots: about twice the damage of the others.
- The three others are close together and lose more fights than they win in teams. HAWK is good in duels but misses often
  in a crowd.
- NOVA rarely sets Pink Barrier against RAVEN, because blades reach round it.

**Stability and cost**

| | 5v5 (9–10 bots) | Free For All, 16 bots |
|---|---|---|
| All bots together, average per physics tick | 0.8–0.9 ms | 1.2 ms |
| Memory growth in a match | about 4 MB | 5 MB |
| Bots stuck longer than 6 seconds | 0 | 0 |
| Destinations that could not be reached | 0 | 0 |

A single match of 30 minutes (203 : 240) ended normally: +3.4 MB, nobody stuck, nobody out of the map.

Repeat any of it:

```
SIM="name:mode:teamA:teamB:level:minutes:seeds" godot --headless --fixed-fps 60 --path . res://tests/bot_sim.tscn
```
