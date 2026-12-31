# VINE BIT art direction

One sentence: **a clean near-future city where living green energy grows through charcoal architecture, and four
heroes you can recognise from their outline alone.**

## Rules

1. Stylised shapes, real materials. Forms are simplified; surfaces still have seams, folds, wear and roughness changes.
2. Silhouette first. If two heroes look alike as black shapes, one of them is wrong.
3. Glow means energy. Only things that carry energy emit light. No glow as decoration.
4. Players before scenery. Combat routes stay clear; saturated colour belongs to heroes, targets and effects.
5. No text or brand from the real world. Every advert, logo and name is invented for the game.
6. Nothing is traced or copied from another game.

## Palette

| Use | Colour |
|---|---|
| Electric green, main accent, action | `#38ff6e` |
| Charcoal, surfaces | `#14181f`, deepest `#07090d` |
| Purple, second voice | `#a06bff` |
| Text | `#f4fff7`, secondary `#a9b4c0` |
| Danger, low health | `#ff4630` |
| Reward, ultimate ready | `#ffd257` |

## Heroes

| Hero | Outline | Materials | Energy | Movement |
|---|---|---|---|---|
| STRIKER | Wide jacket, high collar, spiky hair, floating orbs | Leather, knit, cargo cotton, metal gloves, white soles | Red `#ff3a2a` | Loose, forward, quick |
| HAWK | Pointed hood, tall bow, split coat | Wool, waxed cloth, leather straps, dark metal | Green `#4dff7c` | Light, upright, quiet |
| NOVA | Rounded armour plates, bob hair, heavy boots | Painted shell, rubber joints, holographic trim | Pink `#ff5aa5` | Springy, balanced |
| RAVEN | Broad shoulders, horned helmet, two swords | Blackened steel, layered cloth, lacquer | Purple `#b46bff` | Heavy, rolling hips, slow recovery |

Faces: brow and eyes carry the expression. Blink every 2 to 5 seconds, eyes never perfectly still, expressions fade in
under 0.2 s. Skin gets a warm back light so it does not look like plastic.

## Materials

Every hero has 2048 px albedo, normal, emission and one packed map (occlusion, roughness, metal). Edge wear and crease
shading are baked. Metal is rough where it is touched. Lower texture tiers use the smaller mip levels of the same file.

## Light

| Preset | Sun | Shadows | Mood |
|---|---|---|---|
| Sunrise | Low, peach | Lilac | Calm |
| Day | High, warm white | Neutral grey | Reference for balance |
| Sunset | Low, orange | Violet | Dramatic |
| Night | Blue moon | Blue, never black | Lamps, holograms and energy lead |

Players must stay readable in all four. Bloom starts above 1.0 only, so white armour does not bloom.

## Effects

Each effect has three layers at most: a shape that explains it, a trail or ring that shows its size, and small particles.
Effects never cover the crosshair for longer than a few frames. "Reduced effects" halves particles and removes screen
tint; "Reduced flashes" removes bright bursts.

## Interface

Two cut corners, a coloured edge, condensed bold type. Primary action is solid green and there is one per screen.
Arabic uses Cairo and mirrors the menus; the touch controls keep their sides in both languages.

## Budgets

| Thing | Budget |
|---|---|
| Hero on screen, including hair | 35 to 62 thousand triangles at the nearest detail level |
| Large building | up to 70 thousand, reduced automatically with distance |
| Draw calls in VINE ARENA | about 250 on Low, 300 on Medium, 500 on High |

The draw call figures were read from the engine during the capture runs. Frame rates on phones have not been measured yet.
