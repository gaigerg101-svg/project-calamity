# CALAMITY trailer: notes (Run 62, builder R)

**What it is:** `trailer/calamity_trailer.mp4`, 59.65 s (the length of GG's track `music/trailer_cutA2_hook_edit.mp3`, used unchanged),
H.264 1920x1080 60 fps + AAC, cut to the music's measured beats. Real gameplay only: every shot is a Movie Maker take of the game
(640x360, scaled x3 nearest once at the end, so every game pixel is a 3x3 block), played by the game's own bots at real damage
(DAMAGE x1, no god mode). Filmed on main with this run's rows ON: NO DIALOGUE, TITLES, MAP, DASH KEY ONLY, CONCISE, BOSS ENDS.

## How it is made (one command each)
| step | command |
|---|---|
| a take | `tools/record.ps1 <beat> <seconds> -Bot -Native [-Class sword/magic/bow] [-Extra ...]`: B's walkthrough bot plays the JUMP TO beat; `tools/r62r/take_log.gd` logs every hit, hurt, boss move and phase per frame |
| a key take (the map) | `-Extra "--r62r_nowalk,--jump=<beat>,--r62r_keys=1.2:M;3.4:Left"`: real key events, no bot |
| the title | `tools/r62r/title_take.tscn` (a Movie Maker take of the real title), then `python trailer/build/title_clean.py` |
| the music's beats | `python trailer/build/onsets.py` (reads a decoded copy; the mp3 is never written) -> `build/onsets.json` |
| the cut | `python trailer/build/cut.py`: `build/shots.json` (shot -> take -> in frame -> music cut points); it refuses a shot where the hero is hurt or still blinking from a hurt |
| the checks | `python trailer/build/check.py`: ffprobe, full decode, blackdetect, the music file's hash, a 1 fps contact sheet, the 6 stills |

## The shots
| time | shot | played by |
|---|---|---|
| 0.00-3.80 | the Headmaster (his new drawings): his gold question sent back by a perfect PARRY, his crimson lantern volley, the phase-line blow's smash zoom | the person fight bot (Run 60), magic + sword; the parry key tapped by the take tool (`--r62r_parry_gold`: F when the gold shot is 30 px away, as a person would) |
| 3.80-4.25 | held on that zoom (the brightest frame) through the music's stop | |
| 4.25-8.57 | home, town (no dialogue) | the route tapes `home.json`, `town.json` |
| 8.57-14.00 | the spar on the terrace | walk bot |
| 14.00-16.45 | the waking: the violet light, the three selves rise | walk bot |
| 16.45-28.07 | the drop: THE ICHOR FOREST title, forest fights (sword), THE DEEP title, the Deep (magic), the Rot Serpent and its big attack | walk bot |
| 28.07-33.68 | THE SNOW title, a bow fight, Rimefang and its leap | walk bot, `-Class bow` |
| 33.68-38.12 | THE WASTELAND title, the Iron Procession's bolt, ram and laser | walk bot |
| 38.12-38.99 | THE MAP opens on CAIRNSPIRE (the road lights, YOU ARE HERE) | key take: M |
| 38.99-39.56 | the CAIRNSPIRE card | JUMP TO beat `cairnspire_card_r62` |
| 39.56-40.67 | the hall opens | |
| 40.67-51.55 | the Headmaster: the windows turn crimson, crook sweep, hall sweeps, lantern volleys, ichor rain, the gold question, the 50 % kneel, the last blows; sword, staff and bow across the cuts | the person fight bot, three seeds |
| 51.55-52.15 | held on the last blow | |
| 52.15-53.27 | black (the music's silence) | |
| 53.27-59.65 | the real title screen on the final hit, then "Chapter 1 · Play free" and "[itch link]" | |

**Said plainly:**
- For the closing take (the kneel and the last blow) the Headmaster starts the take at 40 HP of 700 (`--r62r_boss_hp=40`), so the end
  of the fight fits in one 5-minute capture. The blows, the kneel and his fall are the game's own.
- The title screen is the real one; its menu box, the corner version word and the sub-line are painted out with the title's own pixels
  (the menu's spot from the frame before the menu stands, so the rain there holds still).
- The CAIRNSPIRE card is the game's own card: white letters on black. A black-frame scan lists it (0.6 % of the pixels lit); it is not an empty frame.
- Kill / Spare is gone from the game, so the plan's "frozen on the KILL or SPARE prompt" became the freeze on his last blow.
  Desire's fight and the spare dawn are never filmed (a guard in the take logger quits any take that reaches a finale scene).
- The Headmaster takes start the hero at the measured arrival (level 7, 7 HP): a JUMP TO would start him at level 1.

## Not captured / not in it
- Rimefang's roar close-up: its entrance shows the Q HOLD skip chip the whole time, so two fight shots (its leap, its roll) stand in.
- The Rot Serpent's strike fix (H, on r62next_h): main's erupt is in.
- Game sound on the big hits: tried (Movie Maker keeps the take's sound) but the take's own boss music sits under every hit, only 2 dB below
  it, so mixing it would lay a second song under GG's track; music only.
- The yard's lessons: the spar and the waking took their slot (the lullaby is short).
