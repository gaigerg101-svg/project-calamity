# Project Calamity: prompt archive

**Studio Havoc** (Gaige Geraci, Alex Katsnelson) · AME 294 Games and AI · Fall 2026

Kept from the capstone pitch (late Oct) to the write-up (9 Dec). The report ([REPORT.md](REPORT.md)) points to entries here by their number (P01, P02, ...).

## How to read this log

Every entry has the same seven parts: **date**, **who**, **tool**, **what we wanted**, **the prompt**, **what came back**, and **what we kept, changed or rejected**. Failures are kept on purpose. Five entries are starred (★); each says why it worked, and two of them put a bad prompt next to its better version.

**Who is who:**
- **GG** = Gaige Geraci. **Alex** = Alex Katsnelson.
- **Claude (chat)** = Claude in claude.ai, used as a producer: it turned GG's play notes into written briefs, did research, and ran Suno and ElevenLabs in GG's browser.
- **Claude Code** = the agent that built the game. From Night 01 on, a "lead" agent planned and checked while two to seven "builder" agents worked in their own copies of the project.

**Where the full text lives:** every Claude Code brief is a file in the dev repo (`docs/kickoff/` and `docs/goalNN/KICKOFF.txt`, 96 files from 6 Nov to 2 Dec). The full list is in the [Appendix](#appendix-every-claude-code-brief-in-order). GG's play notes are pasted into each brief word for word, typos kept, so the briefs are also a record of what GG asked for.

**The two sprints:**
- **Sprint 1 (21 Oct to 5 Nov):** the pitch and Calamity **Demo 2**, a 3D game in Godot. It was dropped.
- **Sprint 2 (6 Nov to 2 Dec):** Calamity **Demo 3**, the 2D pixel-art game we shipped, built in 64 numbered runs.

## The five starred prompts

| # | Prompt | Why it is starred |
|---|---|---|
| ★ [P14](#p14---9-nov--claude-code-lane-a--pixellab-animate_character) | PixelLab: "no dark arc" | **Bad vs better.** Telling the image model what NOT to draw failed. Feeding it plain keyframes worked. |
| ★ [P22](#p22---29-nov--gg-with-claude-chat--claude-code-run-57) | Claude Code: a boss with three measurable claims | A boss judged by numbers before anyone draws it. |
| ★ [P26](#p26---30-nov-to-1-dec--claude-chat-in-ggs-browser--suno-v6--the-soundtrack) | Suno: one "Signature" sentence per track | **Bad vs better.** v1 was all breakcore; v2 gave every track its own instrument and rhythm. |
| ★ [P31](#p31---1-dec-1600--gg--claude-code-run-62) | Claude Code: "no dialogue in this game" | GG's raw words became a numbered acceptance list. The biggest scope cut of the project. |
| ★ [P35](#p35---2-dec-morning--gg-with-claude-chat--elevenlabs-music--trailer-plan) | Trailer: plan v3 to v3.1 | **Bad vs better.** Invented taglines read as AI. The game's own words did not. |

---

## Sprint 1: the pitch and Demo 2 (21 Oct to 5 Nov)

### P01 · 8 Oct · GG · Claude (research mode)
- **Wanted:** game ideas a small team could build with AI and ship in two months, after learning in Portfolio Game 2 that AI is weak at levels and environments.
- **Prompt (summary of GG's ask):** deeply research the best-performing games with simple gameplay loops and give feasible ideas a student team can build with AI and make Steam-ready in about two months.
- **Came back:** a report ranking a Balatro-style scoring roguelite first, then a Peglin-style pachinko game, then a Brotato-style arena game. Reason: no spatial levels, and content is data that AI handles well.
- **Decision: rejected as the game, kept as a warning.** We wanted our own world and story. We kept the lesson: AI struggles with levels and environments, so keep scope small. That lesson came back hard in Demo 2.

### P02 · 27 Oct · GG · Claude (research mode)
- **Wanted:** the same question with a Steam release in mind.
- **Came back:** "Last Call" (a cocktail-mixing roguelike) as the top pick; Godot 4 as the engine; Steam's 30-day wait after the fee; warnings about AI art backlash on Steam.
- **Decision:** **kept Godot 4. Rejected the game idea.** The next day we pitched Calamity instead.

### P03 · 28 Oct · GG · Claude (chat) · the capstone greenlight pitch
- **Wanted:** a pitch for the team's final game.
- **Prompt (GG's direction, as recorded that day):** the final game is story-focused, like Deltarune and Undertale, set in GG's Calamity world, with Cuphead and Smash-style arena or run-and-gun combat, mana, and roguelike elements.
- **Came back:** a pitch direction and a one-page plan. This was the version greenlit in class.
- **Decision: kept as the pitch.** Almost every mechanic in it changed later. See "What changed since the pitch" in the report.

### P04 · 29 Oct · GG · Claude Code + Claude (chat) · Calamity Demo 2 setup
- **Wanted:** a 3D game in Godot with a PS2-era low-poly look and Smash-style movement.
- **Prompt (GG's rules):** low-poly, ULTRAKILL-like but colorful dark academia; **no AI-generated enemies, bosses or assets in the game**, only downloaded models (Quaternius, KayKit, Mixamo, Polyy.ai weapon kits); start with a greybox focused on movement.
- **Came back:** a Godot project ("Calamity Demo 2") with movement ported from open-source Smash-like code, downloaded characters, and a run system ("GOAL" runs with builder agents and a judge).
- **Decision:** kept for a week. Dropped on 6 Nov (P11).

### P05 · 2 Nov · GG · ChatGPT image generation · background layers
- **Wanted:** painted parallax backgrounds that do not look AI-made and do not clash with the game.
- **Prompt (the style block GG reused for every layer, one layer per chat, same reference image each time):**
  > soft painterly PS2-era painted matte backdrop, dark academia gothic, rainy blue hour, muted navy / slate / dusty violet with only a few small warm candle-gold lights, low contrast, no pure white or black, big simple shapes, NOT pixel art, no outlines; flat orthographic side view; hard clean edges on flat magenta #FF00FF (fog and blur added in the engine)
- **Came back:** layers that stacked well (about 12 per scene, Hollow Knight and Ori style).
- **Decision: kept, then converted.** In Demo 3, 14 of these layers were turned into pixel art by a script (no new generation) and used as early backgrounds. The rule that came out of it stuck: **one style block, one reference image, one layer per chat.**

### P06 · 2 to 4 Nov · GG · ChatGPT and Gemini · sprites, props and attack effects
- **Wanted:** sprites and effects that look hand-made.
- **Prompt (GG's "less AI" style block for props and icons):**
  > hand-painted gouache-on-toned-paper style, visible brush strokes, flat color shapes, slightly wobbly dark navy outlines, detail only on the focal point, one light source, matte, locked palette #1E2235 #2E3550 #4A5470 #6B6F8E #8A7FA6 #B9B3C9 #C9A45C #7A3B3B plus one accent. AVOID: glossy sheen, airbrushed gradients, rim light everywhere, filigree, tiny detail, perfect symmetry, 3D render look
- **Came back:** good props, but attack effects and projectiles that looked pasted on.
- **Decision: rejected for effects.** On 4 Nov GG ruled that every ChatGPT/Gemini attack effect comes out, and attack effects come only from **pixelfx** (GG's own MIT-licensed library of code-drawn pixel effects), played where the hit lands.

### P07 · 31 Oct · GG · Claude Code · Demo 2 "GOAL 12": the Smash moveset
- **Wanted:** four heroes with full Smash-style movesets, animated with Mixamo motion capture.
- **Came back:** moves GG found clunky, unsatisfying and inconsistent.
- **Decision: rejected. FAILURE KEPT.** GG wrote a rebuild plan: about 14 moves per hero instead of a full moveset, clips picked by GG in a gallery, one hero first until it feels good. Lesson: **AI-driven 3D animation needs a human picking every clip.** Even that was not enough (P08, P11).

### P08 · 2 Nov · GG · Claude Code · the Terraria pivot
- **Wanted:** simpler, better combat.
- **Prompt (GG's direction):** drop the Smash design; simple polished movement (walk, jump, land, dash, a grappling hook); one swing-style attack per weapon; the player takes knockback; accessories earned through progression.
- **Came back:** a simpler 2.5D combat base.
- **Decision:** kept the ideas (dash, grapple, weapons, earned upgrades). All of them carried into Demo 3.

### P09 · about 2 Nov · Alex · story document (character sheets)
- **Wanted:** the cast and the world, so the game has a story to tell.
- **What Alex sent:** a document of character sheets by email ("yo i just sent over a doc to ur email about character sheets and such", in our DMs).
- **Decision:** kept. GG: "Great stuff ... Designs look great." It set up the sister (Seren), the father (Corvin) and the tone.

### P10 · 4 Nov · class panel · scope feedback
- **What came back:** the class panel's main note was **"less is more."**
- **Decision: kept as a standing rule** (it is row E8 of our requests ledger, `docs/GG_WANTS.md`). It was the reason for the restart two days later.

### P11 · 6 Nov · GG + Claude (chat) → Claude Code · the restart: Demo 3 ([`V3_KICKOFF_PROMPT.md`](#appendix-every-claude-code-brief-in-order), brief #4)
- **Wanted:** a game we could actually finish by 2 Dec.
- **Prompt (GG's decision, written into the 47 KB kickoff brief):** start over in a new Godot project; 2D, more Dead Cells style; cut all 3D; less progression and fewer bosses but higher quality; pixelfx as the medium for all attacks; a 45 to 60 minute story at most.
- **Came back:** a fresh project with the movement numbers ported from Demo 2 (with a source note on every value), lint rules for pixel art (640 x 360, integer scale, no blur), and a test suite.
- **Decision: kept. This is the game we shipped.** Sprint 1's lesson in one line: we spent a week on a scope AI could not carry.

---

## Sprint 2: Demo 3, the shipped game (6 Nov to 2 Dec)

### P12 · 6 to 8 Nov · Claude Code (Night 01, Day 01, Night 02) · the hero from a 3D "bake rig"
- **Wanted:** a pixel-art hero without hand animation (GG cannot hand-animate).
- **Prompt (method in the Night 01 brief):** pose free CC0 3D characters (Quaternius) in Godot, render them small, then repaint the frames with Python using pixelfx's shading rules.
- **Came back:** a hero that worked, but GG found it not good enough on Day 01: a crouching hero, and magic with no hand movement or aura.
- **Decision: rejected after three days. FAILURE KEPT.** The Run 07 retro counted **six rebuilds of the hero's body in four days**. We moved the hero to PixelLab (P13).

### P13 · 8 Nov · GG · Claude Code + PixelLab (through MCP) · Run 05
- **Wanted:** PixelLab (a paid pixel-art AI) as the main source of hero animation.
- **Prompt (GG, recorded as request A10):** "Use PixelLab (paid Tier 2) as the main source of hero animation."
- **Came back:** Claude Code could call PixelLab directly (create a character, rotate it, animate it between keyframes).
- **Decision: kept.** PixelLab stayed the main art source to the end, but always with a human or a critic picking frames (P14).

### P14 ★ · 9 Nov · Claude Code lane A · PixelLab `animate_character`
- **Wanted:** a running punch for the hero (the start of the sword attack), 8 frames.
- **Prompts and results (from `docs/pixellab_log_r7.md`):**

  | Take | Prompt | Result |
  |---|---|---|
  | `r7_run_hit1_a` | keys: run windup → run strike | **Kept** frames 0, 1, 3, 5, 7. Frame 2 had a baked dark swoosh round the arm |
  | `r7_run_hit1_b` | "fast running strike, back arm snaps forward" | **Rejected:** no clean strike until frame 8, which has a baked streak |
  | `r7_run_hit1_c` | same keys + **"no dark arc"** | **Rejected:** "giant baked dark arcs on frames 3 and 4 (the words 'no arc' did not stop it)" |

- **Why it is starred (bad vs better):**
  - **Bad:** asking the model in words not to draw something ("no dark arc"). The words put the idea in the prompt and it drew the arc anyway.
  - **Better:** control the model with pictures, not words. First make plain-body keyframes with `create_character_state` (just "mid-stride run, right arm straight forward (closed fist), no weapon"). Then animate only between those keys. End every prompt with the same suffix: "empty hand, no weapon, no motion trail, no effects". Draw the sword as its own layer and the swing arc with pixelfx.
  - Result: by the end of Run 07 the same recipe had made 20+ clips.

### P15 · 9 Nov · Claude Code · the Run 07 retro (`docs/reports/V3_RUN_07_RETRO.md`)
- **Wanted:** an honest review after four days of building mostly the hero's body.
- **Prompt:** an honest look at what went well and badly, written for the next brief.
- **Came back:**
  - The hero had been rebuilt 6 times. UI art: 0 images.
  - We used 49 of pixelfx's 264 effects.
  - Effects had been **picked by name, not by eye**.
  - The brief had overridden GG's known taste. It said "ease to 70%" even though GG had said no attack stops momentum.
- **Decision: kept all of it as rules.** "Freeze the hero method." "Approve before you expand." Effects are chosen from rendered candidates, never by name (request E9). GG's known taste beats the brief, and conflicts are asked in the first message of a run (E10).

### P16 · 11 to 12 Nov · GG · ChatGPT (mock-ups) + Claude Code · the Desire finale (Runs 13 to 19)
- **Wanted:** a final boss: Desire, the voice in the hero's head, in three forms.
- **Prompt (GG's addendum, sent mid-Run 16):** GG's own mock-ups of the arena and of Desire's first form (`docs/art_ref/finale_mockups/`), his ChatGPT arena prompts (listed in Run 16's `ARENA_BRIEF.md`), and the rule that Desire is "it", never he or she.
- **Came back:** a fight with three forms (a tall floating form, a crawling monster, a winged form) and a chase cutscene between them.
- **Decision:**
  - **Kept the design.** Desire's first form is drawn from GG's mock-up.
  - **A rule added later in the project:** nothing shipped may be made by converting a mock-up image. Mock-ups are references only.
  - **Changed in Run 63:** this became the last fight behind the Headmaster's door, not the final boss.

### P17 · 16 Nov · Alex · story and progression concept (`docs/goal27/STORY_CONCEPT.pdf`, 6 pages)
- **Wanted:** a story and route the game could be built around.
- **What Alex wrote (his own words on page 1):** "EVERYTHING HERE IS CHANGEABLE. NOTHING IS PERMANENT. I am completely open to criticism."
  - The route: Home → Forest (a corrupted sacred tree) → Village → Snow (a speed predator, "snow-leopard or wolf") → Wasteland (military) → Academy.
  - The Headmaster as the final boss; Desire as an optional superboss.
  - A Kill / Spare choice at every boss, with consequences at three levels.
  - The concept images are labelled "AI GAMEPLAY VISUALIZATION - NOT FINAL ART".
- **Came back into the game:**
  - **Kept:** the route order, the Forest tree boss, the Snow leopard boss (Rimefang), the Wasteland's military, Cairnspire Academy, and the Headmaster as the final boss.
  - **Changed:** the tree boss was replaced on the default route by the Rot Serpent, and the village was not built.
  - **Rejected:** Kill / Spare (built, then removed in Run 61) and the boy/girl choice.
- **How AI was used:** the story and route are Alex's writing. AI made only the concept images, used to show a scene quickly and never shipped.

### P18 · 16 to 18 Nov · Claude Code (Runs 27, 30, 32) · story lines written by AI
- **Wanted:** a playable story slice with short lines for Seren, Corvin, Desire and the town.
- **Prompt (from the brief's rules):** every line 14 words or fewer (later 12), tagged DRAFT until GG or Alex rewrites it, each with a note of what the speaker wants.
- **Came back:** 121 line entries, about 1,100 words.
- **Decision: rejected. FAILURE KEPT.**
  - GG after Run 31 called out "AI-like lines (the goat)". Run 32 rewrote every line against a world bible. It still read as AI.
  - On 1 Dec GG cut all character dialogue (P31).
  - The lesson: **AI can fill a line count but not a voice.** The words were meant to be Alex's and GG's.

### P19 · 18 Nov · classmates, Alex, the professor · the class playtest → Run 33
- **Wanted:** strangers playing the build.
- **Came back (31 notes):**
  - Spammable dash, shots coming from behind the player, a laser that was too strong, wordy UI, an invisible arena wall, a freeze after the spare, accidental cutscene skips.
  - The professor: understood in 30 seconds, rewarding, no rage bait; think about colour-blind players.
  - Alex: frame the game as Chapter 1 like Deltarune, show a place's name when you enter it, keep small enemies between the bosses. All three shipped (Run 33 and later).
- **Decision:** kept every note. Run 33's brief was titled "a stranger can pick it up and play". Several notes were only fixed in later runs (dash charges in Run 34 and 35, words cut in Run 62).

### P20 · 19 Nov · GG · Claude Code (Runs 34 and 35) · dash, tree, weapons
- **Prompt (GG's play notes and answers after Run 34, `docs/goal34/ANSWERS.md`):** start with one dash, with a second charge as an unlock; a cooldown of about 1 s, like Terraria; double-tap A/D dashes again (plus Left Shift); a very simple branching skill tree; every weapon starts un-upgraded (the bow fires 1 arrow, not 3); and stop over-complicating the UI.
- **Came back:**
  - Dash charges (2 charges, 1.0 s).
  - A branching tree per weapon under Tab.
  - UI rules: a mock-up first next to references, at most 12 words a screen.
- **Decision: kept.** The double-tap dash went back and forth three times (on in Run 35, off in Run 62 after a test showed quick corrective taps dashing off ledges, on again in Run 64 with a settings switch).

### P21 · 23 to 26 Nov · GG · Claude Code + PixelLab (Runs 47 and 49 to 52) · the flicker ("boil") problem
- **Wanted:** bosses that move smoothly. Run 49's brief title says it: "Rimefang rebuilt the way GG asked, animated on a rig so it stops flickering".
- **The problem:** frame-by-frame AI animation "boils". Each frame is redrawn a little differently, so outlines shimmer.
- **Prompt (Run 47 method, then Run 49):** generate the creature's parts once (head, body, legs, tail) with PixelLab, then move the parts on a rig in code, adding drawn frames only where a pose needs them.
- **Came back:** Rimefang and Desire stopped flickering. The same method carried to enemies in Run 55.
- **Decision: kept.** This is one of the three problems in the report.

### P22 ★ · 29 Nov · GG with Claude (chat) · Claude Code Run 57
- **Wanted:** a new, bigger boss for the Wasteland, to replace the Warden's Eye (a searchlight on a mast).
- **The prompt (the paste line that started the run, verbatim):**
  > Main track: a new Wasteland boss (the Iron Procession by default) designed on paper first with three measurable claims (a person bot wins 5 to 8 of 12 fights at real damage, time to kill 90-150 s, every death preceded by a tell the screen showed), a fresh critic before any boss code, its brain ported from allowed-licence code and credited, behind its own row (OFF = the Warden's Eye exactly).
- **Came back:** the Iron Procession, a four-legged siege machine with a searchlight turret, a mortar pod, two gold parry moments and an armour-off final phase.
- **Why it is starred:** it turns "make a good boss" into checks a machine can run. "Wins 5 to 8 of 12 at real damage" means not too easy and not too hard. "Every death preceded by a tell the screen showed" means fair. "Behind its own row" means the old boss stays one switch away if the new one fails. Run 63 later read the final version at 14 wins of 24, just above the target band, so we knew exactly how far off it was.

### P23 · 28 Nov · GG · Claude Code + PixelLab · Run 55, art volume
- **Prompt (GG, verbatim):** "i need alot polsihed imporved and api genrattions much much more minimum 1000-1500"
- **Came back:** 1,117 PixelLab generations in one night. About 67% ended up in drawings that shipped. About 26% were rejected, tests or held back (`docs/pixellab_log_r55.md`).
- **Decision: kept, with a lesson.** A floor on generations made more art. But a third of it was thrown away, and every batch still needed a lead or a critic to look at it.

### P24 · 30 Nov · GG · Claude Code Run 58 · the tutorial redone
- **The prompt (verbatim, from `docs/goal58/KICKOFF.txt`):**
  > THE PRIORITY (GG, 30 Nov 08:14): the tutorial completely redone from scratch: 12 or more gated lessons that teach every move he leaves the yard with, a gate opens only when its move is done, a run-through bot is stopped at every gate, a skilled bot needs 3:30 or more and a novice 8 minutes or more, no timers
- **Came back:** a gated yard tutorial, one lesson per room.
- **Decision: changed twice.**
  - Run 59: GG played it and asked for fewer repeats, shorter rooms and better contrast.
  - Run 63: two rooms cut (nine rooms left).
  - Run 64: seven heavy-contrast landmarks removed ("quickly remove statue from tutorial that random tree").
  - Lesson: bots can prove a gate works. Only a person can say a room is boring.

### P25 · 30 Nov to 1 Dec · GG · Claude Code Runs 60 and 61 · the play-note runs
- **Prompt (Run 61's paste line, part):**
  > GG PLAYED Run 60 and his 1 Dec notes are the acceptance list (N1-N24 in the brief): the spar's health halved, no Desire figure at the waking, the red bags out of the yard ... a real death screen (slower, the world stops, black fade, its own track, continue from the last checkpoint) ... Kill / Spare removed, no white hair mode, a little less air acceleration
- **Came back:** all 24 notes built and on by default.
- **Decision: kept,** with one process note GG added live during Run 61: "dont do meaningless testing I need alot to be itterated and imporved and polsihed". After that, builders polished instead of waiting for long test runs.

### P26 ★ · 30 Nov to 1 Dec · Claude (chat) in GG's browser · Suno v6 · the soundtrack
- **Wanted:** a whole soundtrack where every area has its own melody, the way Undertale does it.
- **v1 (bad):** fight music as breakcore, many tracks built on the same motif. GG: **too much breakcore, not enough identity.** All of v1 was thrown out.
- **v2 (better), the rule:** instrumental; no artist or song names; one line for the role, then key and tempo, then **one "Signature" sentence naming the instrument and rhythm only this track uses**, then the arc, the feeling and the loop. Excluded on every track: "vocals, lyrics, singing, rap, breakcore, drum and bass, amen break, glitch, dubstep, trap".
- **v2 prompt, track 15 (Forest, explore), verbatim:**
  > Forest exploration theme, an old forest at the bottom of a gorge where amber god's-blood seeps from the roots, instrumental, D minor, lilting 6/8, 96 BPM. Signature: the source hymn reborn as a mischievous woodland folk tune on breathy wooden flute and hammered dulcimer, with wood-block and shaker percussion like insects and frogs, a fiddle drone and soft harp. A faint sick amber shimmer underneath. Curious, wary, beautiful but rotting. JRPG forest theme, seamless loop.
- **v2.1:** too many tracks still used the hero's hum, so the town, the road and the snow got their own melodies.
- **Human first:** the hero's motif is **GG's own humming** ("New Recording 3", 32 seconds). It was fed to Suno as audio, because Suno cannot follow a melody written in words. Area tracks were made as "Covers" of a seed track so the motif carries.
- **Came back:** 36 creates, 72 takes. GG picked 18 to download (the month's cap). Full prompts for all 33 cues: project doc `calamity-ost-bible.md`.
- **Why it is starred:** the "Signature" sentence is what stopped every track sounding the same. And the motif came from a human recording, not a text description.

### P27 · 1 Dec · GG · Suno → ElevenLabs Music · out of downloads
- **The problem:** Suno's 18 downloads for the month were used up. GG declined buying more and wanted to stay free.
- **What we did:**
  - Made 5 more game tracks offline by editing the 18 downloads with ffmpeg (no ripping of Suno streams).
  - Remade the missing songs in ElevenLabs Music, each guided by a downloaded Suno song as a reference: home, evening, Seren, the prologue, the academy, the aurora sky in the Snow, and the Forest climb.
- **Decision: kept.** Claude (chat) also refused to screen-record Suno playback to get around the cap. GG agreed.

### P28 · 1 Dec · GG · ElevenLabs Sound Effects · 200 + 101 sound events
- **Wanted:** a sound for every enemy, boss attack and hit.
- **First try failed. FAILURE KEPT:** the ElevenLabs API key in Claude Code's environment was refused (HTTP 401). Run 60's sound lane made placeholder sounds with PixelLab's sound tool instead.
- **What worked:** Claude (chat) typed the prompts into ElevenLabs in GG's logged-in browser, 2 takes per event. Run 61 got 200 files; Run 63 got 101 more events.
- **Prompt examples (verbatim, `docs/audio/SFX_LIST_R63.md`):**
  - `serpent_hurt`: "Giant serpent shrieking hiss of pain, wet and raspy, monstrous"
  - `iron_hit`: "Sword clanging off thick iron armor plate, bright metal ring, sparks"
  - `step_snow`: "Single footstep crunching into fresh packed snow, boot, close, dry crunch, no wind"
- **Decision:** 93 of the 99 new Run 63 sounds wired in. **Nobody listened before shipping** (meters and spectrograms only). That is a real gap, named in the report.

### P29 · 1 Dec · Claude (chat) · trailer music, attempt 1 (Cut A, A2)
- **Wanted:** a 60 s trailer track carrying the game's motifs.
- **Came back:**
  - Cut A, an edit of real tracks (a boss cold open, the lullaby, a forest drop, Rimefang, a bell, a climax, a silence, a final hit).
  - A2, a tighter "hook" edit.
  - Four Suno covers of A2 (not downloadable until 4 Dec).
  - Two ElevenLabs takes guided by A2.
- **Decision:** A2 scored Run 62's trailer. **Rejected the next morning:** GG said "it cuts and contrast too hard" (P35).

### P30 · 1 Dec · GG · Claude Code Run 62 · the trailer pipeline
- **Prompt (GG, verbatim, part):** "plan how we will record gameplay (you do the gameplay) getting all the shots for the trailer".
- **Came back:** real gameplay only. Every shot is a Godot Movie Maker take of a replayable "jump to" point, played by the game's own bots at real damage, scaled 3x with no blur. Cuts are snapped to the music's measured beats by scripts (`trailer/build/`).
- **Decision: kept.** Both trailers were made this way.

### P31 ★ · 1 Dec ~16:00 · GG → Claude Code Run 62
- **The prompt (GG's words, verbatim, typos kept):**
  > we are going to have no dialogue in this game and no real story as the engine, we wont cut the sister tutorial and that stuff just no character dialogue just the screen will instruct you with text on teh screen on indictaors in the game, we just need to continue to make it seamless and i wnat big titles in new areas and maybe something mor elike theres a gool map graphic that shows the map of the game and all the bosses you need to defeat, what you need before you can fight that boss ... it will be linear, and game will be concise and easy to udnerstand
- **How the brief turned it into checks (row D1):** "NO character line anywhere on the route ... a whole-route walk with a line detector: 0 lines of talk drawn".
- **Came back:**
  - 0 lines of talk.
  - Big titles in every area.
  - The map (M): the route as a line of area emblems, a boss icon on each, YOU ARE HERE, and what you need before each boss.
  - Every launch opens the main menu.
- **Why it is starred:** the biggest scope cut of the project, a day before the showcase, and it made the game clearer. The method also mattered. GG's raw voice note stayed in the brief word for word. The lead wrote a "Read as" column and a "Done means" column next to it. Nobody had to guess what "seamless" meant.

### P32 · 1 Dec ~22:00 · GG → Claude Code Run 63, "THE LAST RUN"
- **Prompt (paste line, part):**
  > everything dies too quickly (slower attacks, tougher enemies with health bars, weapons balanced for progression), all three weapons from the sister with a switch reminder, a right-click moment, the yard minus two rooms ... an exit that lights up in every area, the Snow 30 percent shorter, more enemies and three Wasteland gauntlets, bosses balanced by MOMENTS ... grades and medals ... the fight behind the Headmaster's door as the last fight with no heal
- **Came back:**
  - All three weapons from the start.
  - Medals and a results card after each boss.
  - The Snow cut from 43 screens to 30.
  - The Headmaster's hexes.
  - A release folder.
  - Every boss read at real damage on 24 fights.
- **Decision: kept, with honest misses listed in the report** (the serpent had no contact damage yet, two bosses were still a little easy, and the Snow could not be reached by map travel).

### P33 · 1 Dec night · GG · ElevenLabs Sound Effects · boss hits and the snow step
- **Prompt (GG, verbatim):** "come up with sound effects list ... more bosses some upgrades for wepaons ... but mainly normal boss noises when they git hit or make an attack", then "also fix snow wlaking effect and other little things use eleven labs for this".
- **Came back:** 101 events (hit, hurt and stagger for each boss; 37 silent boss attacks; weapon upgrades; footsteps; 4 ambience loops). One event failed (`up_bow_shatter`).
- **Decision:** kept. The snow footstep and landing were replaced. The other new footsteps were left off until GG hears them.

### P34 · 1 Dec night · GG · ElevenLabs Music · new area songs and smoother music
- **Prompt (GG, verbatim):** "need more track for like teh araura boreal area in snow ... sometime sthe music transition happens alot very fast and harsh so we need to fix it to make it better more seamless".
- **Came back:** two songs (the aurora ridge, the Forest climb), plus a music rule for Run 63: switch only on a bar line, 4 s crossfades, a 12 s wait before switching back.
- **Decision:** kept. Music switches on one test walk fell from 46 to 18. One side effect: a new area's song now waited too long to start. GG noticed it in the Forest ("still plays the music from previous area"). The fix was cut from Run 64 for time.

### P35 ★ · 2 Dec morning · GG with Claude (chat) · ElevenLabs Music + trailer plan
- **Wanted:** a better trailer song and a "most hype, well directed" trailer: "the map mainly boss fights, final fall, unlocking the 3 abilities".
- **Music:** four continuous ElevenLabs takes guided by A2 and the title theme. Picked "Crown of Ashes" by measuring loudness and beats: one build, drums at ~21 s, full power at ~41 s, a short breath at 54.5 s and a hit at 55.54 s. GG: "the song is perefcte".
- **Plan v3 (bad):** research-based (Derek Lieu, GMTK, Game Developer: hook first, audio first, highs need lows). But it opened on the card "IT BEGINS WITH A FALL" and had taglines like "EVERY LAND HAS A KEEPER".
- **GG's correction, verbatim:** "remove it begins with a fall start with a game made by STUDIO HAVOC, by Gaige and Alex, then go, make sure text and other visuals like every land has a keeper is not too AI sounding and at the end it should have project calamity chapter one".
- **Plan v3.1 (better):**
  - Only the game's own words on screen (place names, boss cards), plus the studio card, the names, CHAPTER ONE and PLAY FREE ON ITCH.IO.
  - Plain white capitals, no glow.
  - Faster cuts in the first 21 s (no shot over 1.7 s).
  - The full plan is in `trailer/TRAILER_PLAN_V3.md`.
- **Why it is starred:** the AI wrote taglines that sound like every AI trailer. Using the game's own text made the trailer read as ours.

### P36 · 2 Dec 07:56 · GG → Claude Code Run 64 · the final polish and the trailer
- **Prompt (GG, verbatim, part):**
  > mana needs to charge much faster when standing still quickly remove statue from tutorial that arndom tree at the start and anything else that contrast too heavy ... snake boss still needs contact damage if you run into its body/tail ... all the bosses need contact damage like a terraria boss os if you even walk into them you take damage and it doenst just hit back to back you still have invincibility frames ... remove that i built 80% of game that wasnt supposed to be literal and make our name a differnt color me and alex to contrast
- **Came back:**
  - Mana 3 → 10 a second when standing still.
  - Seven yard landmarks removed.
  - A boss title card before each route boss.
  - Contact damage on every boss and enemy (1 health, a push, then a moment of safety).
  - The double-tap dash back, with a setting.
  - The credits fixed.
  - The trailer (59.95 s, 1080p60) on Crown of Ashes and plan v3.1.
- **Decision: shipped as v1.1, with the costs said first.**
  - No boss was balance-read with contact damage on, and the serpent bot won 0 of 12.
  - A quick two-tap correction while hopping still dashes 11 of 20 times.
  - The Forest music fix was cut for time.
  - The final whole-route walk failed one check: the test bot got stuck in the yard's last room. A player can always leave it with SKIP ROOM.

### P37 · 2 Dec · GG + Claude (chat, in GG's browser) · release
- **Wanted:** the build on GitHub and itch, the repo filled in for grading.
- **Came back:**
  - The public repo, Release v1.1, the itch page (the download links to the GitHub zip), and README, PLAN and trailer notes filled in.
  - Claude could not upload the 290 MB zip to itch: its browser tool caps uploads at about 4 MB and cannot work the Windows file picker.
  - A web build was not made: Godot packs everything into one file, and itch caps a single browser-game file at 200 MB.
- **Decision:** kept. Download only for Chapter 1.

---

## Appendix: every Claude Code brief, in order

These are the prompts that built the game. Each is a file in the dev repo. The date is when it entered git. From Run 57 on, the one-line paste that started a run is `docs/goalNN/KICKOFF.txt`.

| # | Added | File | First line |
|---|---|---|---|
| 1 | 6 Nov 20:07 | `MOVEMENT_PORT.md` | Movement port table |
| 2 | 6 Nov 20:30 | `DEMO2_LESSONS.md` | Demo 2 lessons digest (pitfalls to avoid) |
| 3 | 6 Nov 20:30 | `TRANSITION_PLAN.md` | Transition plan: what to take from Demo 2 |
| 4 | 6 Nov 20:30 | `V3_KICKOFF_PROMPT.md` | CALAMITY DEMO 3: THE 2D RESTART |
| 5 | 6 Nov 22:02 | `V3_HOUR_02_HERO.md` | The hero sprite (1 hour, hard stop) |
| 6 | 6 Nov 22:48 | `V3_NIGHT_01.md` | The feel night (8-9 hours, unattended) |
| 7 | 7 Nov 08:21 | `V3_DAY_01.md` | The polish day |
| 8 | 7 Nov 15:11 | `V3_DAY_02.md` | The hero on pixelfx's fighter |
| 9 | 7 Nov 16:39 | `V3_DAY_02_ADDENDUM.md` | GG's rules (7 Nov, evening) |
| 10-12 | 7 Nov 22:22 | `V3_NIGHT_02.md`, `_PLAN`, `_LANES` | Feel, four weapons, two bosses, light |
| 13-14 | 8 Nov 08:01 | `V3_RUN_03.md`, `_PLAN` | Motion, flow, weapon tiers, bosses with intent |
| 15 | 8 Nov 10:54 | `V3_NEXT_COMBAT_FEEL.md` | Impact tiers, stun, real hit sounds |
| 16-17 | 8 Nov 10:54 | `V3_RUN_04.md`, `_PLAN` | Hero polish + combat feel and vetted assets |
| 18-19 | 8 Nov 14:37 | `V3_RUN_04B.md`, `_PLAN` | Animation everywhere + new sounds |
| 20-21 | 8 Nov 17:20 | `V3_RUN_05.md`, `_PLAN` | The first attack, PixelLab via MCP, full pixelfx |
| 22-23 | 8 Nov 23:34 | `V3_RUN_06.md`, `_PLAN` | The whole hero, upgrades, accessories, UI |
| 24-25 | 9 Nov 08:08 | `V3_RUN_07.md`, `_PLAN` | The sword and magic, animated right |
| 26 | 9 Nov 14:42 | `V3_RUN_08.md` | Look, pick, plan; no new features |
| 27-28 | 9 Nov 15:20 | `V3_RUN_09_DRAFT.md`, `V3_RUN_09.md` | The ranger shoots, one Grimoire, sounds that hit |
| 29 | 9 Nov 21:44 | `V3_RUN_10.md` | Polish everything he touches |
| 30 | 10 Nov 08:10 | `V3_RUN_11.md` | Aim and abilities, the first Ichor-warped enemies |
| 31 | 10 Nov 14:42 | `V3_RUN_12.md` | Free, buttery movement, attacks that feel powerful |
| 32 | 10 Nov 22:14 | `V3_RUN_13.md` | The Desire finale, the fall, cinematic beats |
| 33 | 11 Nov 08:38 | `V3_RUN_14.md` | The Desire finale, built for real |
| 34 | 11 Nov 12:59 | `V3_RUN_15.md` | The showcase: the opening fall plus the finale |
| 35-36 | 11 Nov 21:54 | `V3_RUN_16.md`, `_ADDENDUM` | Desire: fast, terrifying, fair |
| 37 | 12 Nov 07:27 | `V3_RUN_17.md` | One fight that looks good and plays fair |
| 38 | 12 Nov 15:00 | `V3_RUN_18.md` | Three forms, original worlds |
| 39 | 12 Nov 22:15 | `V3_RUN_19.md` | The whole fight, timed to the music |
| 40 | 13 Nov 09:16 | `V3_RUN_20.md` | Polish and feel: fewer things, finished |
| 41 | 13 Nov 16:57 | `V3_RUN_21.md` | The first minute and the hero, finished |
| 42 | 14 Nov 08:59 | `V3_RUN_22.md` | The game outside the boss |
| 43 | 14 Nov 16:01 | `V3_RUN_23.md` | The Trials, felt (less is more) |
| 44 | 14 Nov 23:56 | `V3_RUN_24.md` | One game, title to ending |
| 45 | 15 Nov 09:24 | `V3_RUN_25.md` | Light, rewards and a cleaner look |
| 46 | 15 Nov 17:28 | `V3_RUN_26.md` | Polish what GG sees |
| 47 | 16 Nov 18:59 | `V3_RUN_27.md` | A story you can play in one sitting |
| 48 | 16 Nov 21:54 | `V3_RUN_28.md` | The first five minutes, crunchy hits, the Ichor Forest |
| 49-50 | 17 Nov 20:24 | `V3_RUN_29.md`, `V3_RUN_30.md` | The showcase spine; a first act that makes sense |
| 51 | 17 Nov 22:38 | `V3_RUN_31.md` | A first act with room to breathe |
| 52 | 18 Nov 09:25 | `V3_RUN_32.md` | Fix what GG felt, design rooms before building |
| 53 | 18 Nov 23:11 | `V3_RUN_34.md` | Easy to pick up, good to play, fast to test |
| 54 | 19 Nov 16:27 | `V3_RUN_36.md` | A Forest that glows, a boss worth fighting |
| 55 | 19 Nov 18:34 | `V3_RUN_33.md` | A stranger can pick it up and play |
| 56 | 19 Nov 18:34 | `V3_RUN_35.md` | Combat that feels great, a progression you can see |
| 57 | 19 Nov 22:05 | `V3_RUN_37.md` | The Snow, long and alive; Rimefang |
| 58 | 20 Nov 08:21 | `V3_RUN_38.md` | Polish what exists |
| 59 | 20 Nov 12:50 | `V3_RUN_39.md` | Finish what Run 38 left half-done |
| 60 | 20 Nov 16:00 | `V3_RUN_40.md` | The Snow, long and fair |
| 61 | 20 Nov 23:19 | `V3_RUN_41.md` | The Snow on, the Wasteland earned |
| 62 | 21 Nov 07:54 | `V3_RUN_42.md` | New enemies, richer places, the Warden's Eye |
| 63 | 21 Nov 15:41 | `V3_RUN_43.md` | More generations, real animation |
| 64 | 21 Nov 23:30 | `V3_RUN_44.md` | The Wasteland made hard, by design |
| 65 | 22 Nov 09:14 | `V3_RUN_45.md` | Enemies that really attack, bosses that really die |
| 66 | 22 Nov 21:19 | `V3_RUN_46.md` | The Snow leopard, overhauled |
| 67 | 23 Nov 13:49 | `V3_RUN_47.md` | Desire made fluid, the boil fixed first |
| 68 | 24 Nov 18:20 | `V3_RUN_48.md` | Every suite run, the ending's breath |
| 69 | 25 Nov 10:08 | `V3_RUN_49.md` | Rimefang animated on a rig so it stops flickering |
| 70 | 25 Nov 17:04 | `V3_RUN_50.md` | Rimefang you can read and dodge |
| 71 | 25 Nov 21:46 | `V3_RUN_51.md` | Rimefang smooth between every move |
| 72 | 26 Nov 11:14 | `V3_RUN_52.md` | Finish Rimefang, enemies to his standard |
| 73 | 26 Nov 22:00 | `V3_RUN_53.md` | The game flows like a finished metroidvania |
| 74 | 27 Nov 23:52 | `V3_RUN_54.md` | The game plays clean |
| 75 | 28 Nov 22:20 | `V3_RUN_55.md` | Enemies that attack well, far more art |
| 76 | 29 Nov 15:53 | `V3_RUN_56.md` | The first ten minutes, slow and clear |
| 77-78 | 29 Nov 22:54 | `goal57/KICKOFF.txt`, `V3_RUN_57.md` | A new Wasteland boss, the fall removed |
| 79-80 | 30 Nov 08:27 | `goal58/KICKOFF.txt`, `V3_RUN_58.md` | The tutorial completely redone |
| 81-82 | 30 Nov 18:53 | `goal59/KICKOFF.txt`, `V3_RUN_59.md` | GG's play notes; the real final boss begun |
| 83-85 | 1 Dec 00:03 | `goal60/KICKOFF.txt`, `V3_RUN_60.md`, `V3_RUN_60_MUSIC.md` | The last night before the showcase; the music goes in |
| 86-88 | 1 Dec 07:59 | `goal61/KICKOFF.txt`, `V3_RUN_61.md`, `V3_RUN_61_SOUND.md` | GG played Run 60; ElevenLabs sounds go in |
| 89-90 | 1 Dec 15:58 | `goal62/KICKOFF.txt`, `V3_RUN_62.md` | No dialogue, the map, big titles |
| 91-93 | 1 Dec 21:30 | `goal63/KICKOFF.txt`, `V3_RUN_63.md`, `V3_RUN_63_SOUND_MUSIC.md` | The last run; boss hit sounds, two new songs |
| 94-96 | 2 Dec 08:00 | `goal64/KICKOFF.txt`, `V3_RUN_64.md`, `V3_RUN_64_TRAILER.md` | The final polish and the trailer |

Every run also wrote a report in `docs/reports/V3_RUN_NN.md` (what was built, what failed, the numbers). Those reports are where each "came back" above was checked.
