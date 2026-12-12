# Project Calamity: Report

**Studio Havoc:** Gaige Geraci, Alex Katsnelson · AME 294 Games and AI · Fall 2026

**Build:** v1.1 (2 Dec 2026), Windows · [Release v1.1](https://github.com/gaigerg101-svg/project-calamity/releases/tag/v1.1) · [itch.io](https://gaiger101.itch.io/project-calamity) · [Trailer](trailer/calamity_trailer.mp4)

**Prompt archive:** [PROMPT_LOG.md](PROMPT_LOG.md). Entries are cited below as P01, P02, and so on.

- [Part 1: Game Design Document (the game we shipped)](#part-1-game-design-document)
- [Part 2: Human Reflections (what the AI did, and what we did)](#part-2-human-reflections)

---

# Part 1: Game Design Document

## 1.1 The game in one sentence

**A 2D pixel-art action platformer where a boy leaves home with three weapons and fights through a corrupted forest, a frozen mountain and a war-torn wasteland to face the Headmaster of Cairnspire Academy, parrying anything that glows gold.**

| | |
|---|---|
| Genre | 2D action platformer, boss-focused, linear (Dead Cells and Hollow Knight feel, Terraria-style boss fights) |
| Engine and platform | Godot 4.7.2, GDScript; Windows 10/11, 64-bit; a 290 MB download |
| Look | Pixel art at 640 x 360, scaled up in whole numbers only (no blur, no smooth zoom) |
| Length | Chapter 1. A skilled test bot finishes the route in about 12 minutes; a first-time player takes much longer (we never timed a full first-time run) |
| Players | 1, keyboard and mouse or controller |
| Team | Gaige Geraci (design, build direction, art direction, sound); Alex Katsnelson (story, characters, world, scope, the showcase presentation) |

## 1.2 Core loop

**Enter an area → fight through its rooms → earn ichor and powers → beat its boss → see your grade → move on.**

- **Moment to moment:** move, jump, dash and attack. Watch the enemy's tell (crimson = danger, gold = can be parried). Parry the gold back, punish the opening, and spend mana on a weapon's special.
- **Room to room:** most rooms are fights. Some sealed rooms ("gauntlets") lock the walls and send waves. When a room is clear, a lantern at the exit lights up in the area's colour, so you always know where to go.
- **Area to area:** each area ends in a boss with a name card, then a results card with a grade and a medal.

## 1.3 Controls

| Action | Keyboard + mouse | Controller |
|---|---|---|
| Move / drop through a thin platform | A, D / S | Left stick |
| Jump (double jump once earned) | Space | A |
| Attack (aims at the mouse) | Left click or J | X |
| Weapon special (costs mana) | Right click or K | Y |
| Switch weapon: sword, magic, bow | 1, 2, 3 | D-pad |
| Dash | Left Shift, L, or double-tap A / D (a setting turns double-tap off) | B |
| Parry (anything gold) | F | |
| Grapple to a ring (once earned) | E or middle click | |
| Skills (spend ichor) | Tab | Back |
| Map | M | |
| Pause | Esc | Start |

## 1.4 Reward, Damage and End

**Reward**
- **Ichor:** dropped by enemies. Spent in **Tab** on a branching upgrade tree for each weapon. Every weapon starts un-upgraded.
- **Powers on the route:** movement powers such as the double jump and the grapple. Each is taught in the room where it is given.
- **Mana:** filled by hitting and parrying, and refilled quickly while standing still (10 a second). A special costs 25.
- **Score, grade and medal per area:**
  - A live score at the top right counts kills, streaks, parries, rooms cleared with no hit, and things found.
  - Finishing an area gives a grade (S, A, B or C) and a medal (BONE, SILVER or OPAL). Gold is kept for parries only, so there is no gold medal.
  - After every boss a results card counts up the time, hits, kills, parries, best streak and points, then stamps the medal. The map shows each area's medal.
- **The kill:** a boss's last blow freezes the screen for a moment and zooms in, then the results card plays.

**Damage**
- Enemy and boss attacks cost health. Every attack has a tell drawn on screen first.
- **Contact damage (added in v1.1):** running into any enemy or boss body costs 1 health and pushes you out. Then you are safe from every hit for a moment (1.5 s after a boss, 1 s after an enemy), so hits never chain.
- Being hit slows your run for half a second. Rimefang's spiked pit costs 2.
- The Headmaster's **hexes** seal one move (double jump, grapple or special) for 12 s after a violet warning. The HUD shows the sealed move crossed out with a countdown.
- **Death:** the world stops, a black fade, its own music. Then you continue from the last checkpoint. Boss intros are skipped after a death.
- If a room ever traps you, **Esc > SKIP ROOM** opens the next one.

**End**
- **The last fight:** behind the Headmaster's door, Desire (the voice that woke the hero's power) in three forms: a tall floating form, a crawling monster and a winged form, with a chase between them. There is no heal before it. You enter with at least 5 health, and each form starts at the health you had at the door.
- Then the END OF CHAPTER 1 card and the credits.
- **After the credits**, CONTINUE opens the town. From the map you can travel and refight bosses (the Snow is marked NOT YET, see section 1.10).
- The story is **unfinished on purpose**. This is Chapter 1, a frame Alex proposed at the class playtest.

## 1.5 Progression: the route

The route is linear. The map (M) shows it as a line of area emblems with a boss icon on each, YOU ARE HERE, and what you need before each boss.

| # | Area | What happens there | Boss |
|---|---|---|---|
| 1 | **Home Valley** (home, town) | Wake up at home and walk through town. No dialogue: the screen tells you what to do in a few words | |
| 2 | **The yard** (9 tutorial rooms) | One lesson per room, and a gate that opens only when you do the move: move, jump, attack, combo, dash, parry, air attack. In THE WEAPON room each iron breaks only to one weapon's special | |
| 3 | **The spar** with Seren, your sister | A short duel. At the end your power wakes (a violet light) and **three weapons stand before you: you take all three** | |
| 4 | **The Ichor Forest** and **the Deep** | First real enemies (Mawroot, Gold Bloom, Logroller, Rot Crow, Hanging Husk, Lantern Bloom, Sap Lurker). Glowing shrines. The double jump | **The Rot Serpent** |
| 5 | **The Snow** (30 screens: trail, frozen falls, aurora ridge, the mountain) | Climbing, wind and grapple rings. Prayer Bells, Cubs, Frozen Pilgrims, Rime Fencers and more | **Rimefang** |
| 6 | **The Wasteland** (trenches, wire, vents) | Troopers, Flare Kites, Mules, Grenadiers, Wire Sappers; three sealed gauntlets with waves | **The Iron Procession** |
| 7 | **Cairnspire** (the academy hall) | The academy at the end of the road | **The Headmaster** |
| 8 | Behind the Headmaster's door | The last fight, no heal | **Desire** (three forms) |

**Bosses**

| Boss | What it is | What makes it different |
|---|---|---|
| The Rot Serpent | A huge rotting serpent in the Forest | Burrows and erupts, spits bursts, hits with spears; its tail sweeps the floor |
| Rimefang | A starving snow leopard poisoned by Ichor | Fast, then it pants (your window). Ice shards after a roar, faster pounces in later phases, a spiked pit in phase 3 |
| The Iron Procession | A four-legged siege machine of the war | Three armour plates in phase 1: a perfect parry breaks one. Then a ram, a mortar, a turret bolt, a leap that sends shockwave rings |
| The Headmaster | The academy's master, with a shepherd's crook and crimson lanterns | Lantern volleys, ichor rain, a "gold question" to parry, and hexes at 66% and 33% health |
| Desire | It woke the hero's power; it is never named on screen | Three forms with drawn tells; leaps that mark where they will land |

**Difficulty.** Every boss was played 24 times by a test bot at real damage, aiming for 6 to 12 wins out of 24 (a fair fight that still beats you sometimes). These readings are from the night before v1.1, before contact damage (see section 1.10 for v1.1):

| Boss | Wins out of 24 | A win takes |
|---|---|---|
| Rot Serpent | 6 | 70-87 s |
| Rimefang | 10 | 113-128 s |
| Iron Procession | 14 (a little easy) | 126-181 s |
| Headmaster, sword | 16 (too easy) | 103-124 s |
| The last fight | 7 | 51-88 s |

## 1.6 Art direction

- **One look:** dark-academia gothic pixel art in the style of Dead Cells, at 640 x 360. It uses a locked palette of navy, slate, dusty violet and candle-gold. Each area has its own light: amber glow in the Forest, aurora in the Snow, burning drums in the Wasteland night, candles in Cairnspire.
- **Colour means something:**
  - **Gold** means "you can parry this", and is never used for anything else.
  - **Crimson** means danger.
  - The hero's only glow is his eye (opal: silver, cyan, violet, rose). He has no mouth, no body aura and no wings.
- **Where the pixels come from:**
  - Characters, enemies, bosses and most backgrounds: PixelLab (a pixel-art AI), picked frame by frame.
  - Big creatures (Rimefang, Desire, enemies): generated as parts, then moved on a rig in code, so they do not flicker (P21).
  - Every attack and hit effect: pixelfx, a code-drawn effects library made by Gaige (P06).
- **Hard rules (in the project's rule file):**
  - Sprites are never scaled, rotated or blurred in the engine. No smooth zoom (only an instant 2x zoom in key moments). No full-screen flash.
  - Nothing shipped may be a converted mock-up image.
  - Never merge a look that is worse than the last one Gaige played.

## 1.7 Sound and music direction

- **Music:** an orchestral JRPG score (piano, strings, choir without words, live drums in fights, symphonic metal for bosses). No lyrics and no breakcore.
  - Every area has its own melody and signature instrument: an accordion polka for the town, a celesta waltz for the Snow, a slide guitar and bugle for the Wasteland, a harpsichord fugue for Cairnspire.
  - Each boss quotes its area's melody inside a melody of its own.
  - The hero's theme comes from Gaige's own humming.
  - About 27 tracks are in the game, made with Suno and ElevenLabs Music (P26, P27, P34).
- **Music rules:** music switches only on a bar line, with 4 s crossfades and a 12 s wait before switching back, so it never cuts hard.
- **Sound effects:** about 200 ElevenLabs sound events, 2 takes each (P28, P33):
  - every enemy's tell, attack and death;
  - each boss's intro, signature moves, hit, hurt and stagger;
  - UI, map, cards and footsteps.
  - Movement and attack sounds are locked: no new sound replaces them without Gaige's yes.

## 1.8 UX flow

- **Launch:** always the **main menu**: NEW GAME, CONTINUE, SETTINGS, CREDITS (USE FOR GRADING), and a CHEATS / LAB switch that starts OFF.
- **Teaching:**
  - The yard teaches every move with a gate. Short tips show at most six words, three times each: TAB: SPEND ICHOR, SWITCH: 1 2 3, F: PARRY THE GOLD, PARRY BREAKS ITS ARMOUR, RIGHT CLICK: SPECIAL, FOLLOW THE LIGHT.
  - No screen on the route shows more than 12 words at once outside Tab and Settings.
- **Knowing where you are:**
  - A big title the first time you enter each area (HOME VALLEY, THE ICHOR FOREST, THE DEEP, THE SNOW, THE WASTELAND, CAIRNSPIRE).
  - A boss name card before each route boss.
  - The map (M).
  - The exit lantern that lights when a room is clear.
- **HUD:** health, mana, the three weapons with the one in hand lit, a sealed-move countdown during hexes, the score and medal at the top right, and a small health bar over a hurt enemy.
- **Pause (Esc):** resume, map, settings, save, SKIP ROOM (in its own colour), main menu, quit.
- **Death to control:** a short death screen, then back at the last checkpoint.
- **Saving:** at checkpoints. CONTINUE picks up there.

## 1.9 What changed since the pitch, and why

Our greenlight pitch (late October, P03) and the game we shipped are almost different games. Every change came from playing a build and cutting what did not work. The class panel's note on 4 Nov was **"less is more"** (P10). We took it more and more literally.

| In the pitch | In the game | Why |
|---|---|---|
| 3D, PS2 low-poly look, Smash-style movesets (Calamity Demo 2) | 2D pixel art at 640 x 360 | After a week, AI-made 3D animation and levels still felt clunky (P07). We restarted on 6 Nov to make less, but make it good (P11) |
| Four or five playable classes (sword, ranger, mage, rogue, summoner) | One hero with three weapons (sword, magic, bow), **all three from the start** | Fewer weapons, each polished. Until Run 62 you picked one; after playing it, Gaige asked for all three from Seren, with a reminder to switch (Run 63) |
| A roguelike with runs, a hub, and Smash-style arenas | A linear route with permanent upgrades, a map, and Terraria-style bosses | A roguelike loop needs content AI cannot level-design well (P01). A linear route let us polish every room |
| Story-heavy like Deltarune, with lots of dialogue | **No character dialogue.** The screen instructs with short words and in-world lights | The AI-written lines read as AI (P18). Alex's dialogue would not fit in time. Gaige cut all dialogue on 1 Dec (P31) |
| Kill or Spare at every boss | Removed | Alex's concept wanted real consequences at three levels (P17); we could only build the choice itself. Gaige removed it after playing Run 60 (Run 61) |
| Desire as the final boss | The Headmaster is the final route boss, and Desire is the last fight behind his door | Alex's concept (P17) made the Headmaster the final boss. Desire keeps its finale |
| Breakcore fight music | An orchestral score with a melody per area | v1 was "too much breakcore, not enough identity" (P26) |
| A Forest "sacred tree" boss (the Sapheart) | The Rot Serpent | Replaced on the route in Run 36 ("a boss worth fighting"); the Sapheart stays in the files |
| A searchlight boss in the Wasteland (the Warden's Eye) | The Iron Procession | A new, bigger boss for the Wasteland, designed on paper with numbers first (P22). The Eye stays one switch away |
| A long Snow | The Snow cut by 30% (43 → 30 screens) | Playtests: it dragged and some rooms had no threat |
| Hunter Exam-style trials at the academy; a village; Alex's next areas | Not in Chapter 1 | Too big for the deadline; they are the next chapters (see `PLAN.md`) |

## 1.10 Known issues in v1.1

- **Contact damage** shipped on every boss and enemy on the morning of the showcase. No boss was re-tested with it on, and the Rot Serpent bot won 0 of 12 fights. Boss health was lowered by 20% to make up for it, but a person may find the bosses harder than the table in section 1.5.
- **Double-tap dash** is back, but a quick two-tap correction while hopping still dashes 11 times out of 20. Esc > SETTINGS > DOUBLE-TAP DASH turns it off.
- **The tutorial's last room:** the final test walk of v1.1 stalled in THE WEAPON room (the test bot, not a person). Esc > SKIP ROOM always gets you out.
- **Music:** entering the Forest, the previous area's music plays a little too long before the Forest's starts.
- **After the credits:** the map cannot travel to the Snow (a freeze we could not reproduce in time, so we cut that one destination).
- **The Wasteland:** respawning after a death there stalls for about 2.7 s.

---

# Part 2: Human Reflections

## 2.1 The short answer: what did the AI do, and what did we do?

**The AI built almost everything you can see and hear. We decided what it should be, judged every build by playing it, and threw away most of what it made.**

- Neither of us wrote code by hand, and Gaige is not an artist. Every line of code, every test and every tool in this game was written by Claude Code (a few pieces adapted from credited open-source projects).
- Every sprite started as a PixelLab generation. Every song and sound effect came from Suno or ElevenLabs.
- But none of it chose itself. The game exists in its shape because of human calls:
  - a restart from 3D to 2D a month before the deadline (P11);
  - Alex's route, his Headmaster and his Chapter 1 frame (P17, P19);
  - cutting all dialogue a day before the showcase (P31);
  - "gold means parry, nothing else";
  - the hero's theme hummed into a phone;
  - dozens of builds played and written up in Gaige's own words.

| Craft | What the AI did | What we did |
|---|---|---|
| **Design** | Turned play notes into numbered checks; ran bots to measure balance, length and fairness; proposed defaults | Chose the game, the route, every cut and every "good enough". Alex wrote the story concept (P17) |
| **Code** | All of it: about 64 runs of Claude Code, with a lead agent and up to 7 builders working in parallel copies | Gaige played every build and wrote the next brief from what he felt. He never wrote code |
| **Art** | PixelLab drew the characters, enemies, bosses and most backgrounds; Claude Code rigged and placed them | Gaige set the look (palette, rules, references, mock-ups) and approved or rejected by eye. Gold means parry. No converted mock-ups |
| **Effects** | Claude Code picked and placed effects from pixelfx | pixelfx is Gaige's own library. After Run 07, effects were picked by eye, never by name (P15) |
| **Music** | Suno and ElevenLabs Music wrote the tracks; Claude (chat) wrote the prompts and ran the tools | Gaige set the direction (orchestral, no lyrics, a melody per area), hummed the hero's theme, picked takes by ear and rejected all of v1 (P26) |
| **Sound** | ElevenLabs made about 200 sound events (about 400 files) from written prompts | Gaige asked for each kind of sound and keeps the movement sounds locked |
| **Story and words** | Claude Code drafted 121 lines; they were cut | Alex wrote the concept and the cast. Gaige decided that the screen, not characters, tells the player what to do |
| **Trailer** | Bots played the game for the takes; scripts cut them to the beat; ElevenLabs made the song | Gaige chose the song, the shot list, the cards on screen and the final cut (P35) |
| **Presentation** | Claude made an empty slide template in the game's look, with real screenshots | Alex wrote and built the showcase talk on it and presented the game on 2 Dec |

## 2.2 Human First: we decided what to make, and why

- **The world was ours before any AI touched it.** Calamity is Gaige's world, made before this class. Alex built the story structure on it (P09, P17). Most of the shipped route follows Alex's page 3 in order: home, a corrupted forest, a snow predator ("snow-leopard or wolf"), a military wasteland, the academy and the Headmaster.
- **We framed it together.** At the class playtest Alex asked for a Chapter 1 frame like Deltarune, place names on screen when you enter an area, and small enemies kept between the bosses. All three are in the game: the CHAPTER 1 and END OF CHAPTER 1 cards, a big title for each area, and enemy rooms on the way to every boss.
- **We wrote rules before generating.** The palette, "gold = parry", "no smooth zoom, no flash", "free assets only (PixelLab is the one paid exception)" and "the hero has no mouth" were set before the art was made. They went into the project's rule file, which every Claude Code run reads first.
- **We picked a pipeline to match our weakness.** We cannot hand-animate. So we chose a 2D style, a pixel-art AI built for animation (PixelLab), and a code-drawn effects library (pixelfx). Earlier plans needed 3D animation (Demo 2) or painted backgrounds (ChatGPT, P05), and we dropped them.
- **We decided what not to make.** The restart on 6 Nov (P11), the dialogue cut (P31), Kill / Spare removed, the Snow shortened by 30%, two tutorial rooms cut. Each cut made the build better within a day.

## 2.3 AI in the Middle: the tool chain, and why

| Craft | Tool we used | Why this one | Tried and dropped |
|---|---|---|---|
| Code, tests, tools, balance bots | **Claude Code** (a lead agent with parallel builders, overnight runs of 4 to 9 hours) | It could hold a whole Godot project, run the game headless, and check its own work with tests and screenshots | Bitmagic (the course's first tool; not used for the capstone) |
| Producer, research, briefs | **Claude (chat)** | It turned Gaige's voice notes into numbered briefs (P31), did trailer and music research (P35), and drove Suno and ElevenLabs in the browser | |
| Sprites, animation, backgrounds | **PixelLab** (through MCP, so Claude Code could call it) | Made for pixel art and animation between keyframes; it keeps one character consistent | **3D bake rig** (CC0 3D models rendered to pixels, P12): stiff, rebuilt 6 times. **ChatGPT / Gemini sprites and effects** (P06): looked pasted on. **Mixamo / KayKit 3D** (Demo 2, P07) |
| Attack and hit effects | **pixelfx** (Gaige's own MIT library of code-drawn effects) | Every effect in one look, in our palette, with no AI image look | ChatGPT / Gemini attack effects, removed 4 Nov |
| Music | **Suno** (v6, Covers of a seed track), then **ElevenLabs Music** | Suno could carry a motif from a real recording. ElevenLabs filled the gaps after Suno's download cap | Suno v1 breakcore (rejected). Buying more Suno downloads (declined) |
| Sound effects | **ElevenLabs Sound Effects**, typed in the browser | Best quality for short game sounds | The ElevenLabs API key (refused); PixelLab's sound tool (placeholders in Run 60) |
| Trailer | **Godot Movie Maker + bots** for footage, **ElevenLabs Music** for the song, scripts by Claude Code for the cut | Real gameplay, frame-perfect and repeatable | AI video tools (Runway, Higgsfield) were not used: we wanted every shot to be the real game in one look. That means the trailer has no AI-generated shots (see 2.6) |

**How we worked with the AI, in one loop:**
1. Gaige plays the newest build and says what he feels (a voice-to-text note, typos and all).
2. Claude (chat) turns it into a brief. Gaige's words stay word for word, next to a "read as" and a "done means" check for each one (P31, P36).
3. Claude Code runs overnight: a lead plans, builders build in parallel, critics and bots check. It writes a report saying what is green, what is not, and what to press to see it.
4. Gaige plays again. Only Gaige closes a request. The AI can only mark it "claimed".

## 2.4 Three problems we solved with AI, and how

**1. Animation that flickered ("boil")** (P12, P14, P21)
- **The problem:** frame-by-frame AI animation redraws the creature a little differently every frame, so outlines shimmer. Rimefang and Desire looked like they were vibrating. Telling PixelLab what not to draw did not work: "no dark arc" produced dark arcs (P14).
- **How:** we stopped asking for whole frames. PixelLab made each creature's parts once (head, body, legs, tail), and Claude Code built a rig that moves those parts in code. It added drawn frames only where a pose needed them (Run 47 for Desire, Runs 49 to 52 for Rimefang, Run 55 for enemies).
- **Result:** the boil stopped, and one approved drawing stays the same in every frame.
- **What we learned:** **AI image models are good at a drawing, bad at sameness across frames.** Control them with pictures (keyframes, parts), not with words.

**2. Bosses that were too easy, too hard or unfair** (P22, P32)
- **The problem:** Gaige's notes said things like "everything dies way too quickly" or "the serpent is too easy". A builder agent cannot feel that.
- **How:** we turned "fair and fun" into numbers a bot can measure. A test player that only reads the screen fights each boss 24 times at real damage. The target is 6 to 12 wins out of 24, a win in 100 to 180 s, and no death without a tell shown first. The Iron Procession was designed on paper against those three claims before any code (P22). Balance changes were then made by "moments": a gold parry that breaks armour, Rimefang's pit, the Headmaster's hexes.
- **Result:** Rimefang landed in the band on every measure (10 of 24, about 2 minutes a win). For the others we knew exactly how far off they were (Run 63).
- **Where it failed:** contact damage. Every version that cost health dropped the test player to 0 wins, so we shipped it on Gaige's word without a reading (section 1.10). **A bot can measure balance; only a person can say if it feels fair.**

**3. A trailer with no camera crew** (P29, P30, P35)
- **The problem:** we needed a 60 s trailer of real gameplay, and nobody could play perfectly and record at the same time. In Gaige's DM to Alex: "Early gameplay sorry it's hard to play and record at same time".
- **How:**
  - Claude Code built "jump to" points that replay any moment of the game exactly the same way.
  - Bots played them at real damage while Godot's Movie Maker recorded at 60 fps.
  - A script measured the song's beats and snapped every cut to them. It refuses any shot where the hero is hurt.
  - We researched how real trailers are cut (hook first, audio first, highs need lows).
- **Result:** a 59.95 s trailer at 1080p60, cut to the beat.
- **The human part:** Gaige rejected the first song (it "cuts and contrast too hard"). He also rejected the AI's taglines because they sounded like AI (P35). The final plan uses only the game's own words.

## 2.5 Human Last: how we judged, fixed and owned the result

- **Gaige played the builds.** He wrote what he felt, and those notes became the next acceptance list. 24 of his notes went into one run (P25); his 7 a.m. notes on showcase day became Run 64 (P36).
- **Only a human closes a row.** Our ledger of requests (`docs/GG_WANTS.md`) lets the AI mark a row "claimed" with what to press to check it. Only Gaige can mark it done.
- **We threw a lot away:** all of Suno v1, all 121 AI-written lines, about a third of one night's 1,117 PixelLab generations, three trailer songs, two tutorials, a whole 3D game.
- **We caught the AI's blind spots:**
  - It picked effects by name instead of looking at them (P15).
  - It followed its own brief over Gaige's known taste (P15).
  - It ran long test suites while Gaige wanted visible change. In his words: "dont do meaningless testing I need alot to be itterated and imporved and polsihed" (P25).
  - Its bots had turned a feature off for themselves and so hid a real player problem: the double-tap dash dashing players off ledges.
- **We said the misses plainly.** Section 1.10 and every run report list what is not done. The release notes ship v1.1 with its costs said first (P36).

## 2.6 What we learned AI is good at, and not good at

**Good at (from this project):**
- **Volume and speed of code.** 64 runs in 27 days built a 2D action game with eight areas, five bosses, about 30 enemy types, a map, saves, a skill tree, menus and a trailer pipeline. None of us could have written that code.
- **Checking itself, when the check is a number.** Bots read boss balance on 24 fights, measured how long the tutorial takes, and checked that a gate cannot be skipped. Blind "reader" agents shown only screenshots told us whether the screen explains itself.
- **Tools nobody asked for, when asked to be honest.** The Run 07 retro (P15) found our real problems better than we did.
- **Following a precise brief.** The more a prompt said what "done" means (P22, P31), the better the result.

**Not good at (from this project):**
- **Taste and feel.** It cannot tell if a swing feels good, a room is boring, or a joke lands. Its dialogue read as AI (P18), and so did its taglines (P35).
- **Listening.** No AI in our pipeline could hear. Sound was checked by meters and spectrograms. Three runs in a row reported "nobody has listened".
- **Sameness across frames and words.** It drew good single frames but flickering animation (problem 1). It wrote good single lines but no consistent voice.
- **3D levels and animation**, at our skill level. That is why Demo 2 failed (P07). The research warned us in October (P01) and we did not listen.
- **Knowing when to stop.** It added switches, tests and process faster than it removed them. Run 07 counted 333 feature switches and a 25-minute test gate. Gaige had to keep saying "less is more".

**What we would do differently:**
- Restart into 2D a week earlier.
- Get Alex's words into the game before cutting the dialogue.
- Put a person, not a bot, on every balance change.
- Make two or three AI video shots from our own stills for the trailer, so it mixes AI shots with gameplay the way the rubric asks.

## 2.7 Reflections by member

### Gaige Geraci (design, build direction, art direction, sound)

I came into this class with no coding background. The biggest thing I learned is that the AI will build exactly what you describe. So the job is describing it well, and then playing it honestly.

My best prompts were not clever. They were my own play notes, kept word for word, with a clear "done means" next to each one (P31, P36). My worst prompts were vague goals like "polish everything", or orders not to do something ("no dark arc").

The hardest call was cutting the dialogue the day before the showcase. We had spent days on lines, and Alex wanted to write them. But the AI drafts read like AI, and there was no time to do it right. The game got clearer the same night.

What I would keep: one person who plays every build and says what he feels, and an AI that is not allowed to close its own work.

### Alex Katsnelson (story, characters, world, presentation)

Alex gave the game its shape as a story. His character sheets in early November set up the cast: Seren the sister, Corvin the father, and the tone of the world (P09). His 6-page story and progression concept on 16 Nov set the route the game still follows: home, a corrupted forest, a snow predator, a military wasteland, the academy, and the Headmaster as the final boss (P17).

He worked the way the course asks for: human first. He wrote the story himself and used AI images only to show an idea fast, marked on the page as "AI GAMEPLAY VISUALIZATION - NOT FINAL ART". He opened the concept with "EVERYTHING HERE IS CHANGEABLE. NOTHING IS PERMANENT. I am completely open to criticism." That is why the team could cut so much without a fight.

He was also the one keeping the scope honest. At the class playtest he framed the game as Chapter 1 and asked for place names on screen, and both shipped. When the dialogue was cut a day before the showcase, his answer was: "i'm not worried about the dialogue like that i suspected the scope was too large". He had flagged that risk early.

For the showcase, Alex built and gave the presentation. That is the part of the project where the story he wrote reached an audience in his own words.

## 2.8 What we would do next

- **Chapter 2:** Alex's next areas (the mountain town, the secret prison, the academy investigation), and the story with real dialogue written by Alex and Gaige.
- **A person-tested balance pass** for contact damage, the Headmaster and the ranged weapons.
- **A web build under 200 MB** (compressed audio), so the game plays in the browser on itch.io.
- **The small fixes in section 1.10.**
