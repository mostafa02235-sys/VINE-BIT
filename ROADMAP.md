# Roadmap

## Open polish
- Measure FPS, memory and heat on real phones; tune the presets from those numbers.
- Dedicated strafe clips (strafing currently turns the hips over the forward run).
- Balance pass for all four heroes: RAVEN is strongest and HAWK weakest when bots play them (docs/AI.md).
- Skins for the four heroes (the menu section is ready).
- Hand IK for bow and swords; dedicated turn and stop clips.
- Skeleton-level LOD for heroes, needed once many heroes share a map.
- Sounds for the new surfaces and the slide.

## Done
- Phase 1: engine, lobby, STRIKER, VINE ARENA, APK builds.
- Phase 2: four complete heroes, hero menu, training ground, robots, layout editor.
- Phase 3: The Visual Update – models, faces, effects, arena, lobby, Arabic, graphics settings.
- Phase 4: Play VS Bots – bots, teams, match rules, scoreboard, commands, simulations.

## Phase 5 – Control Point
- 5v5 Control Point with the bots from Phase 4. Roles, areas and the 'defend' order are in place; the mode, its zone rules
  and its screen are not.

## Later – online and content
- Server-authoritative networking: players and bots already act only through `PlayerInput`, and `MatchConfig`, `MatchGame`
  and `MatchStats` hold rules without any interface. Needs a hosted server, accounts and matchmaking.
- Larger map, Battle Royale, inventory, skins, progression.
