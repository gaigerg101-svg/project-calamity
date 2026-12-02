# Project Calamity trailer, plan v3 (2 Dec, morning)

**Replaces v2.** GG: the A2 track "cuts and contrasts too hard". He wants the trailer to be mostly **boss fights**, plus **the map**, **the final fall** and **unlocking the 3 abilities**: the most hype, best-directed version, based on real trailer practice.

## 1. The new track
Made in ElevenLabs Music as **one continuous piece**: no splices, sections that rise out of each other, one short breath, then the final hit. It was guided by A2 and the title theme, so the motifs carry over.

| File (repo `trailer/music/`, Desktop "Calamity Trailer") | What it does | Pick |
|---|---|---|
| `trailer_v4_crown_of_ashes.wav` / `.mp3` | Music box theme alone, then cellos; drums in at ~21 s; a march that climbs bar by bar (~143 bpm, a bar ≈ 1.67 s); full power from ~41 s; **a short breath at ~54.5 s, THE HIT at 55.54 s**, then the ring-out to 60.0 s. Biggest jump between half-seconds: 7-10 dB, only at the breath and the hit. | **Default** |
| `trailer_v4b_ashen_oath.wav` / `.mp3` | The smoothest build of the four (no jump over 6 dB until the end), but it fades out with **no final hit** | Spare |
| `trailer_v4c_forgotten_keep.wav` / `.mp3` | Flat for 25 s, then one step up; fades, no hit | Spare |

**Measured on Crown of Ashes** (onset scan; Claude Code re-measures with `trailer/build/onsets.py` and snaps every cut to its numbers):
- quiet intro 0-21 s (RMS about -22 dB, a small dip near 5.5 s);
- drums from ~21 s (-17 dB);
- strong bar hits at ≈ 27.03, 28.70, 32.07, 33.74, 38.78, 41.70, 43.40, 45.07, 46.74, 48.83, 50.53, 52.20, 53.89;
- **the breath 54.5-55.5**, **the hit 55.54**, ring-out to 60.0.

A2 (`trailer_cutA2_hook_edit`) and the Run 62 cut stay as the **fallback** only.

## 2. What the research says (and how this plan uses it)
| Rule | Source | Here |
|---|---|---|
| Open strong: an intense action moment in the first seconds; no logo up front (attention fades after ~5 s) | Derek Lieu via GMTK and PC Gamer | A 3 s flash-forward of **the final fall**. The logo comes only at the end |
| Do audio first; cut the picture to the music | Derek Lieu (PC Gamer) | Every cut sits on a measured onset of Crown of Ashes |
| Highs need lows; "lows don't look low unless there's a high" | Derek Lieu (PC Gamer) | A quiet home / town act, then the climb, then a boss wall |
| A text card says one thing about the game, then the trailer shows it | Derek Lieu (Game Developer) | 3 short cards, each followed at once by the thing it names |
| Text is the only thing on screen; keep it inside title-safe | Derek Lieu (Firewatch breakdown) | Cards on black or a darkened still; centered; never over a fight |
| Hide the HUD | Game Developer, "Salvage your trailer" | No HUD except the map and the boss name cards |
| Hook, then exposition, then escalation; leave questions | GMTK, "How to make an indie game trailer" | Desire is shown for under a second, never named |
| Risers, whooshes and hits carry transitions; never leave an empty bar | trailer sound design (Ableton / The Solos, Krotos, trailer-music coaching) | Each map move gets a whoosh; boss cuts get the boss's own roar or hit from `audio/sfx/el61` + `el63` |
| A trailer with music only feels dry; sound design makes each cut feel intended | Game Developer, "Salvage your trailer" | Game sounds layered under the music (Section 5) |

## 3. Three acts on Crown of Ashes (≈ times; snap to onsets)
| Time | Music | Picture | Text on screen |
|---|---|---|---|
| **0:00-0:03** | music box, alone | **HOOK, a flash-forward of THE FINAL FALL** (JUMP TO `desire_3`, "DESIRE: THE FALL"): the hero diving through the crimson sky, 2 shots of ~1.5 s, the eye glowing. No name | none |
| 0:03-0:05.5 | theme | 10-frame dip to black | **IT BEGINS WITH A FALL** |
| 0:05.5-0:10 | cellos | home in the rain, the town, Seren walking ahead (3 shots, 8-frame dissolves; no dialogue) | none |
| 0:10-0:14 | soft pulse | the yard: one perfect parry against Seren, one dash | none |
| 0:14-0:17 | first riser | the road to the cliff, then **THE AWAKENING FALL** (beat `awakening`: violet light) | none |
| **0:17-0:21** | swell into the drums | **THE PICK, the three abilities:** the three selves rise. Then SWORD, STAFF, BOW, 1.2 s each, each landing one hit | one word each, lower third, title-safe: **SWORD** · **STAFF** · **BOW** |
| **0:21-0:22.5** | drums in | **THE MAP** opens (key take M); the route line on the Ichor Forest; YOU ARE HERE | (the map is the text) |
| 0:22.5-0:27 | march | THE ICHOR FOREST title (the game's own), a sword fight, then **the double jump unlock** (`climb_out`: the game's 0.9 s unlock stop) | the game's own unlock card |
| 0:27.0 | bar hit | **MAP**: the line draws on to the Snow (0.8 s, whoosh) | |
| 0:27.7-0:32 | | THE SNOW title, **the aurora ridge wide** (`snow_s5`, 1.7 s), **the hook unlock** (`snow_shrine`), a hook swing across the gorge, a bow fight | the game's own unlock card |
| 0:32.07 | bar hit | **MAP**: the line to the Wasteland | |
| 0:32.7-0:38.7 | | THE WASTELAND title, **the Wasteland's power unlock** (Claude Code names it from the game; the heat lift / long swing), staff spells into soldiers | the game's own unlock card |
| 0:38.78 | bar hit | **MAP**: the line reaches CAIRNSPIRE, the road lights come on | |
| 0:39.5-0:41.7 | riser, everything gathers | darkened still of the hall doors | **EVERY LAND HAS A KEEPER** |
| **0:41.7-0:52** | full power: **one boss per bar** | 1. the Sapheart: roots erupt. 2. the Rot Serpent: erupt and spears. 3. Rimefang: pounce and ice lances. 4. the Iron Procession: ram and cannon. 5. the Headmaster: crimson windows, lantern volley. 6. **a perfect parry of his gold question**, then his kneel | each boss's own name card for ~0.4 s at the start of its bar (not Desire) |
| **0:52-0:54.5** | the peak | a glimpse of Desire's last form (under 1 s, no name), then **THE FINAL FALL** in full: the hero dives after it. This pays off the opening | none |
| 0:54.5-0:55.5 | **the breath** (reverse swell) | slow push on the hero's glowing eye; the frame darkens. No white flash (locked: no full-screen flash) | none |
| **0:55.54** | **THE HIT** | **PROJECT CALAMITY**: the real title screen, cleaned, on the hit | the logo |
| 0:57-1:00 | ring-out, music box | the same screen | **CHAPTER 1 · PLAY FREE** · [itch link] · small: STUDIO HAVOC |

**Why this order:** it matches the hype curve. The mystery hook comes first, then a quiet home so the highs land. The fall and the three powers are the "story engine". The map turns travel into one readable spine. A wall of bosses fills the loudest 10 s, the final fall pays off the hook, and the title lands on the hit.

## 4. Look and cut rules
- **One look:** 640x360 takes scaled x3 nearest once at the end. No smooth zoom. Slow motion only by frame holds (pixel art can't be resampled).
- **Cuts:**
  - Act 1 uses 6-10-frame dissolves, which answers GG's "too hard".
  - Acts 2-3 use hard cuts, but only on measured onsets, never mid-bar.
  - Every act change is carried by a riser or whoosh, not by silence.
  - The only near-silence is the 1 s breath before the hit.
- **No HUD** except the map and the boss name cards. Hide the Q HOLD skip chip (it ruined Rimefang's entrance in Run 62).
- **No hero hurt-blink** in any shot (`cut.py` already refuses those).
- **Text:** the game's capitals font (alagard), white with a thin gold rule, 1.2-1.5 s, 6-frame fade, centered, inside title-safe (10 % margins). At most 5 words. Nothing else moving under it.
- **Spoilers:** Desire is never named and never on screen for more than 1 s at a time.

## 5. Sound layer (from the game's own ElevenLabs files)
The music stays at 0 dB. Sounds sit at -8 to -12 dB; the music ducks -3 dB for 250 ms under each.

| Moment | Sound |
|---|---|
| each map move | `el63/map_open` + a whoosh |
| area titles | `el63/area_title_sting` (-14 dB) |
| each unlock | `el63/power_unlock` |
| each boss name card | `el61/boss_name_card` + that boss's roar / intro (`boss_rimefang_roar`, `boss_iron_intro`, `boss_serpent_intro`, `boss_sapheart_intro`, `boss_headmaster_intro`) |
| boss impacts | `el63/<boss>_hit`, `_hurt`; Rimefang `ice_lances`, Iron `ram`, Serpent `erupt` |
| the parry | the game's locked parry sound |
| the Headmaster's kneel | `el63/headmaster_stagger` |
| the hit (55.54 s) | `el61/boss_defeat_boom` at -6 dB under the music's hit |

## 6. Capture list for Claude Code
**Reuse Run 62's takes where they fit.** New takes:
1. `desire_3` (DESIRE: THE FALL): 3 takes. This one time, lift the Run 62 guard that quits takes in finale scenes.
2. `awakening`: the fall and the pick, once per class (sword / staff / bow).
3. The three unlock stops: `climb_out` (double jump), `snow_shrine` (the hook), and the Wasteland's power.
4. The map at four route stages (Forest, Snow, Wasteland, Cairnspire), as key takes (`--r62r_keys=...:M`). If the route line can't draw live, use the four map frames in order.
5. `snow_s5` aurora ridge, wide, no fight.
6. Boss name cards: the Sapheart, the Rot Serpent, Rimefang (chip hidden), the Iron Procession, the Headmaster.

## 7. Rubric check (capstone trailer)
- **Hooks in the first 3 s:** the final fall.
- **The shot list drives it:** hook, gameplay truth, call to action. This table is it.
- **AI shots plus real gameplay in one look:** the music and sounds are AI. The rubric also asks for **AI shots**. Add 2-3 short AI clips made **from the game's own stills** (image-to-video: rain, clouds and light moving on a real frame, then pixelated to 640x360 nearest), so they share the look. Best spots: the academy on its cliff (0:05), the sky before the awakening fall (0:14), Desire's silhouette in the crimson sky (0:52). If none are made, the README must say which parts are AI (music, sounds).
- **Sound timed to cuts:** every cut is on a measured onset, with the sound layer in Section 5.
- **Ends on the title and a call to action:** yes.

## 8. Fallback
`trailer/calamity_trailer.mp4` (Run 62, A2 track, 59.65 s, 83 MB) stays in the repo until the v3 cut passes `trailer/build/check.py`.
