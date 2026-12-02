# Arena art: drop a PNG in, it shows

This folder is where the arena paintings go. Until a painting is here the game shows nothing extra (the plain rooms), or, with
**F2 > DESIRE > ARENA BLOCKOUT** on, a flat grey placeholder plate with a label that says what belongs there and how big it must be.

## How to drop one in
1. Save the picture as a PNG with the exact name and folder below.
2. Start the game (or open the Godot editor once so it imports the file). That is all: no code, no switch.

```
art/arenas/<phase>/<stage>/<layer>.png

phase   chamber | ledge | fall
stage   s0 (100% health) | s1 (about 66%) | s2 (about 33%) | s3 (the phase is won)
layer   far | mid_far | mid_near | fg | light
```

Example: `art/arenas/chamber/s0/far.png`.

- **You do not need every stage.** A stage without its own PNG keeps the nearest earlier stage's (s2 uses s1's, else s0's). One `s0/far.png`
  alone already gives the Chamber a backdrop for the whole fight.
- **You do not need every layer.** A layer without a PNG stays empty (or grey, with the blockout switch on).
- A PNG always shows, with or without the blockout switch.

## The layers (back to front)
| Layer | What it is | How it moves |
|---|---|---|
| `far` | The far backdrop, the big view. Fills the whole picture, no transparency | slowest |
| `mid_far` | The far middle (far columns, towers). Transparent where the layer behind shows | slow |
| `mid_near` | The near middle (near pillars, the big set piece). Transparent elsewhere | nearly with the room |
| (play) | The room itself: floor, walls, the fighters. Not a PNG | 1 : 1 |
| `fg` | Foreground silhouettes, in front of the fighters. Keep it to the top and bottom edges: the middle must stay clear | faster than the room |
| `light` | Light and weather, ADDED on top (black = no change, brighter = more light) | with the room |

## Names
The folder names are the code's ids. What the player sees: `chamber` = **the Hall**, `ledge` = **the Cloister**, `fall` = the Fall.

## Sizes (px) for the Hall (`chamber`; play space 1120 x 480, the camera can see 1152 x 568)
| Layer | Size | Scrolls at |
|---|---|---|
| `far` | 768 x 400 | 25% of the room's speed |
| `mid_far` | 896 x 440 | 50% |
| `mid_near` | 1024 x 504 | 75% |
| `fg` | 1408 x 672 | 150% |
| `light` | 1152 x 568 | 100% |

The scroll speed is not a setting: it comes from the size. A layer is exactly as big as it needs to be to cover the screen from one end of the
arena to the other, so a wider PNG simply scrolls faster and a 640 x 360 one does not scroll at all. A PNG of another size still shows: it scrolls
at the speed its size gives. Every layer's bottom edge lines up with the bottom of the view when he stands on the floor (the floor line is
60 px above the bottom edge of the play-speed layers).

## Sizes (px) for the Cloister (`ledge`; play space 1600 x 480, the camera can see 1904 x 588)
| Layer | Size | Scrolls at |
|---|---|---|
| `far` | 832 x 400 (a crop of the shared sky, below) | 15% |
| `mid_far` | 1024 x 432 | 30% |
| `mid_near` | 1280 x 496 | 51% |
| `fg` | 2536 x 702 | 150% |
| `light` | 1904 x 588 | 100% |

## Sizes (px) for the Fall (`fall`; the box is 960 x 480, the camera can see 1056 x 480 before the turn)
| Layer | Size | Notes |
|---|---|---|
| `far` | 904 x 496 (a crop of the shared sky) | 160 px of it are for the turn (it swings in from the east), 96 px for the horizon rising |
| `light` | 1056 x 480 | 100% |

The Fall has no `mid_far`, `mid_near` or `fg` plate: its middle is the **cliff strip**, which is a depth timeline, not a loop (next section).

## The shared sky: one picture for all three places
The far sky (the storm, the sea of cloud, dim far spires, the dead god on the horizon) is ONE picture, so the sky through the Hall's windows
and its broken wall, the Cloister's sky and the Fall's sky after the turn are the same sky.

```
art/arenas/shared/<s0..s3>/far.png      1064 x 496
```

The sky has four pictures of its own: `s0` the storm with the dead god hidden, `s1` the god revealed on the lit horizon, `s2` the storm torn
open with the moon behind it, `s3` the dawn (without the sun's disc: the game draws that). The game picks the one each place needs: the Hall
always `s0`; the Cloister `s0`, `s1`, `s2`, `s2`; the Fall `s0`, `s1`, `s3`, `s3`. A missing one falls back to the one before it.

Each place shows its own part of it: the Hall the 768 x 400 that starts 232 px from the left, the Cloister the 832 x 400 that starts
232 px from the left, the Fall the 904 x 496 that starts 160 px from the left. Put the dead god about 880 px from the left, on a horizon
300 px from the top: it is then whole in the right third of all three. A place's own `far.png` (for example
`art/arenas/ledge/s1/far.png`) still wins over the shared one.

## The Fall's cliff strip: a timeline of 8 bands
The cliff he falls past (the dead god's spine) never loops. It is 8 bands from the Cloister down to the ground, chosen by how far the fight
has got. Each band has ONE landmark picture, shown once, and filler pictures in 3 variants that fill the gaps (never the same one twice
running). The right edge of every picture is the cliff's face.

```
art/arenas/fall/strip/b<N>_landmark.png        304 x 384   (band 1: 1392 x 1008, it is the underside of the whole Cloister)
art/arenas/fall/strip/b<N>_filler_a.png        304 x 192   (and _b, _c)
```

| Band | What | The landmark (once) |
|---|---|---|
| 1 | The Cloister's underside | the snapped tongue stub, the broken rib, arcade footings, the backs of the statues |
| 2 | The faculty terraces | one terrace garden with a villa front and cypresses |
| 3 | The stacks | stacked dormitories with one laundry line across a gap |
| 4 | The Ichor Works | the drill bored into a vertebra, brass pipes up the spine, one crane |
| 5 | The slag slums | the shanty town on scaffolds (seen far left, after the turn) |
| 6 | The bare spine | one huge clean vertebra with a deep amber seam |
| 7 | The foundations | the spine's root and the first rib arches, on both sides |
| 8 | The bottom | the ground line, the slab, the lake |

Bone first: a building on the cliff is at most two values away from the bone behind it. Only 96 px of the strip show beside the fall before
the turn; all of band 1 shows under the Cloister and on the way over the Edge.

## The colours
`data/colour_script.json` tints every layer per phase and stage (grade, key light, sky, fog), so paint in mid values and let the script set
the mood. `docs/design/ARENA_BRIEF.md` (Run 16, session 3) will list every phase and stage with a prompt.

## The look
- 1 picture pixel = 1 game pixel. The game is 640 x 360 and never scales a picture. A mock-up from ChatGPT must be brought down to the size
  above first, or it will be far too big. **One command does it** (crop to the layer's shape, nearest-neighbour resize to its exact size,
  the game's palette, saved in the right folder): `python tools/r16/arena_fit.py picture.png shared 0 far` (phase, stage, layer;
  `--anchor bottom`, `--out`, `--sizes`: see the top of the file and `docs/design/ARENA_BRIEF.md`, section 0.1). Then clean it up by hand.
- Edges are hard: the game snaps every pixel to fully solid or fully clear, so soft, feathered edges become ragged. Paint hard edges.
- Dark and dull behind the fight: the brightest colours belong to the hero, Desire, attacks and pickups (`art/palette.json`).
- GG's rules for the backdrops (12 Nov): bone, sky, light and weather lead; buildings stay low-contrast silhouettes; the academy is elite at
  the top and poorer going down. The mock-ups in `docs/art_ref/finale_mockups/` are inspiration only, never assets.
- Gold means parry only. Keep gold out of the backgrounds.

## What happens at a stage change
When Desire's health crosses a stage line the game swaps to the next stage's pictures with a stepped dither dissolve (48 ticks, 8 steps), stone
falls through the frame and the camera shakes lightly. Nothing to set up: paint s1, s2, s3 as the same place, further broken.

Code: `game/world/arena/arena_stack.gd` (the stack, the loader, the stage change), `game/world/arena/arena_blockout.gd` (the grey plates).
