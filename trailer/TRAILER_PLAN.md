# CALAMITY trailer plan v2 (1 Dec 2026)

**Goal (the capstone rubric):** a 30 to 60 second AI trailer in `/trailer/`, as an MP4, with real gameplay.

## What the research says (and what we do with it)
| Rule | Source | Our trailer |
|---|---|---|
| Gameplay in the first seconds. Slow intros and logos up front lose viewers; attention fades after about 5 s. | Derek Lieu (Firewatch, Among Us, Dead Cells trailers), via Game World Observer, PC Gamer, Game Developer | A 4 s cold open of the Headmaster fight. The logo comes only at the end. |
| Hook, then genre, then content. | Lieu, via Push to Talk | Hook = the boss. Genre = a fast action platformer (the move montage). Content = the areas and bosses. |
| Pick the music first, then cut to it. | Lieu; Game Developer's indie trailer guide | The track is made first. Cuts land on its hits. |
| Three acts: a quiet set-up, a building middle, a huge end. | Sound On Sound (Gothic Storm), Rareform Audio | Lullaby, then drop and build, then climax. |
| Highs only feel high next to lows. | Lieu, via PC Gamer | A stop at 0:38 (the bell) and 1 s of silence at 0:52. |
| A stopdown (a pause) before the drop makes the drop bigger. After the last big hit, let it ring; add nothing. | Rareform Audio; UJAM | The silence, then one final hit with the title, then only the music box tail. |
| Record many takes of each action. Don't show the hero taking damage unless it makes a point. | Lieu, via Game Maker's Toolkit | 3+ takes per shot; clean hits only. |

## The music (in `trailer/music/`, copies on the Desktop in "Calamity Trailer")
| File | What it is |
|---|---|
| **trailer_cutA2_hook_edit** (the new structure, ready now) | An edit of the real songs, built to the rules above: boss cold open (33), lullaby (01), Desire's whisper, forest drop (24), Rimefang (25), bell (33), climax (33), silence, final hit, lullaby (01). 59.7 s. |
| **CAL TRAILER v3 / v3b** (Suno, 4 takes) | Suno covers of A2: one smooth arrangement on the same melodies and timing. Audio influence is 70 for v3 and 55 for v3b. They live in Suno's "CAL OST v2" workspace. **Downloading one needs 1 bought download ($2.99), because the monthly ones are used up until 4 Dec.** |
| trailer_cutA_motif_edit, trailer_cutB_* | The first versions (slow intro). Superseded. |

## The timing (A2; the Suno covers follow the same sections)
| Time | Music | Shot (real gameplay; JUMP TO beat) |
|---|---|---|
| 0:00-0:04 | a braam and the boss theme, then a hard stop | the Headmaster fight: a gold parry, then his crimson lantern volley (`cairnspire_r59_hall`) |
| 0:04-0:14 | the lullaby on music box | quick and clean: the hero moving through home and town, the yard lamps, the spar with Seren, a parry (`home`, `town`, `yard`, `spar`) |
| 0:14-0:16 | whispering choir, a riser | the awakening: the eye opens (`awakening`) |
| 0:16-0:28 | **the drop**: drums, the forest melody; a hit every 2 bars | forest fights, one cut per hit; the forest boss card and one big attack at about 0:26 (`forest_wake`, `deep_canopy`, the forest boss) |
| 0:28-0:38 | faster: horns, double-kick | Snow: the ridge run, a fight. Rimefang's card and pounce at about 0:32. The Wasteland trench and the Iron Procession card at about 0:36 (`snow_s5`, `snow_boss`, `wasteland_w4`, `wasteland_r57`) |
| 0:38-0:40 | **stopdown**: one bell | the Cairnspire title card (`cairnspire`) |
| 0:40-0:52 | the climax | the Headmaster fight, cuts every 1-1.5 s; he kneels at 0:51 |
| 0:52-0:53 | **silence** | frozen on the real KILL or SPARE prompt |
| 0:53-0:59.7 | one final hit, then the lullaby alone | the CALAMITY logo on the hit, then a slow shot of the spare dawn with "Chapter 1 · Play free" and the link |

## Rules
- **Capture:** `tools/record.ps1` with `--jump=<beat> --take=<seconds>` (Movie Maker, 1080p60, overlays hidden).
- **Screen text:** no character dialogue. The in-game area titles and boss cards only.
- **Game sound:** only on the big hits, about 12 dB under the music.
- **Export:** H.264 MP4, 1080p60, at most 60.0 s, saved as `trailer/calamity_trailer.mp4`, linked from the README.
- **Cut areas:** if an area is cut from the game, swap in another shot from the same act.
