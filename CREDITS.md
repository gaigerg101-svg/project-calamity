# Credits

Project Calamity, Demo 3. A student project for ASU AME 294. Made by GG with AI help; every AI tool used is listed in `docs/AI_LOG.md`, every licence in `docs/LICENSES.md`. The in-game credits screen reads this file.

## Tools and code

- **Godot Engine 4.7.2**, MIT licence. Copyright (c) 2014-present Godot Engine contributors, Copyright (c) 2007-2014 Juan Linietsky, Ariel Manzur. https://godotengine.org/license
- **gdUnit4** v6.2.3 by Mike Schulze, MIT licence (`addons/gdUnit4/`, development only). https://github.com/MikeSchulze/gdUnit4
- **pixelfx** by Patch (GG), MIT licence, Copyright (c) 2026 Patch and Hugo Duprez; parts adapted from Sprite Fusion pixel art VFX (Hugo Duprez, MIT) and Hollow Crown (rehan-remade, MIT). `tools/pixelfx/` with its LICENSE and NOTICE.md. https://github.com/patch-gg/pixelfx . The Patch Pixel typeface is Patch's own and is not part of the MIT licence.
- **Input Helper** v4.7.0 by Nathan Hoad, MIT licence (`addons/input_helper/`, added by the lead when the controller glyphs are built). https://github.com/nathanhoad/godot_input_helper
- **Godot-Menus-Template** v1.7.2 by Marek Belski (Maaack), MIT licence, Copyright (c) 2022-present Marek Belski. The settings file, settings, input-name and pause code of the playtest menu are adapted from it (`game/ui/menus/`, each file keeps the MIT notice). https://github.com/Maaack/Godot-Menus-Template
- **Animated 2D Fog (Optional Pixelation)** by Tennisson, MIT licence (after Gonkee's fog shader), from godotshaders.com (https://godotshaders.com/shader/procedural-2d-fog-with-pixelation/): its value noise, fbm and domain warp are in our ground fog (`game/fx/shaders/ground_fog.gdshader`, the header kept). Also used, CC0 (no credit needed, listed anyway): "Screen fog with camera offset" by sanlor, "Pixelated God Rays+" by Leo Volcano (`game/fx/shaders/window_shaft.gdshader`), "Wind with pixel snapping" by Stixxy, "Animated Grassy Wind or Cloud Shadow Pixel Patches Overlay" by thatisuday (GG's drop, 17 Nov; `docs/goal30/GG_DROP_LOG.md`).
- Code, tools and docs written with **Claude Code** (Anthropic). See `docs/AI_LOG.md`.

## Fonts

- **Alkhemikal** by jeti, CC BY 4.0. https://www.dafont.com/alkhemikal.font . Licence note: `assets/approved/fonts/Alkhemikal_LICENSE.txt`.
- **Alagard** by Hewett Tsoi (Pix3M), free with credit. https://www.dafont.com/alagard.font . Licence note: `assets/approved/fonts/alagard_LICENSE.txt`.

## Music and sound

- **Music:** "Celesta in the Snow", "Tick-Tock Waltz" and "Untitled" were made with **Suno** (AI) by GG.
- **Sound effects** (hits, swings, jumps, landings, steps) were made with **ElevenLabs** (AI): "Sound effects generated with ElevenLabs (elevenlabs.io)". Raw takes are in `audio/source/`.
- **Impact Sounds** and **RPG Audio** by **Kenney** (www.kenney.nl), CC0: boss stingers (`audio/stingers/`), coin pickup and bell toll (`audio/sfx/kenney/`). Credit is appreciated, not required.

## Art and animation

- Concept art, backgrounds and cut-scene stills were made with **ChatGPT Images** (AI) and **Gemini** (AI), directed by GG. Hero, enemy and boss sprites are baked from 3D models by a separate bake rig and finished with Python tools; they are listed in `docs/AI_LOG.md` as that pipeline fills in.
- Planned bake sources (3D models stay outside this repo; the baked sprites are what ships):
  - **Quaternius**: Universal Base Characters, Modular Character Outfits (Fantasy), Universal Animation Library 1 and 2, Bestiary Dungeon Monsters. CC0 / Quaternius Asset License v1.0. https://quaternius.com
  - **Kay Lousberg (KayKit)**: Adventurers, Skeletons, Character Animations 1.1, weapon bits. CC0. https://kaylousberg.com
  - **Shyr**: Golem2 ("STAN / Golem2"). CC0.
  - **Mixamo** (Adobe) animations. **Kevin Iglesias** free animation packs.
  - **Polyy.ai** weapon packs (CC0, AI-generated), if used.
- Controller and keyboard glyphs: **Kenney Input Prompts**, CC0 (planned).
- Since Day 02 / Night 02 (7-8 Nov 2026) the hero, the Ichor Golem and Desire are drawn in code on **pixelfx**'s fighter rig
  (MIT, see above) and rendered to sprite sheets; the 3D bake is retired for them. Their attacks and effects start from pixelfx
  moves and effects (sword-combo, dash-strike, earth-stomp, thrust, claw-swipe, meteor-call, laser-bolt, plasma-shot,
  arcane-beam, blink-in/out, time-stop, holy-pillar, feather-burst, rain, god-rays and others), some through forks adapted
  from Sprite Fusion (MIT), as each fork's header says.
- From **Demo 2** (our own earlier prototype): the wet-floor reflection maths (ported from a 3D shader into the 2D
  `game/shaders/wet_floor.gdshader`), frame-data and mana numbers (`docs/FRAME_DATA.md`, `docs/MANA.md`) as starting values.

## Thanks

Terraria, Calamity Mod and Dead Cells were reference points for feel and density only. No names, sprites, code or music from them are used.

## Packs added in Run 04B (8 Nov 2026; full list with paths in `docs/ASSETS_INVENTORY.md`)

- **Helton Yan**: Pixel Combat (with Beto Bezerra), Old-School Shonen SFX, Weather Elements, Surreal Drones. CC BY 4.0. https://heltonyan.itch.io
- **m6x11** font by **Daniel Linssen** (managore), free with credit. https://managore.itch.io/m6x11
- **Not Jam Blackletter 13** font by **Not Jam**, CC0. https://not-jam.itch.io
- **Pixel Art Lantern Pack** by **Karsiori**, CC0.
- **Pixel Art Crosshairs** by **Aspecs**, free (credit not required).
- **Universal Transition Shader** by **OldDewS** (licence per its GitHub repo; checked before it ships).
- **SBS Noise Texture Pack** (Screaming Brain Studios), CC0.
- **Dark Dungeon tiles** by **Raou** (test strip only), free, credit asked.
- **Gothic Items** by **Karnation Karnage**: licence not stated, placeholder only until the author answers.
- Motion reference only (no pixels ship): rvros Adventurer, 2D SL Knight, Merakintsugi idle/walk sample.

## Sword combat sounds (Run 05, 8 Nov 2026)

- Sword swings and hits (`audio/sfx/sword/`, `audio/sfx/impact/`, listed file by file in `audio/sfx/PICKS.md`) use sounds from **"Pixel Combat"** by **Helton Yan** (with Beto Bezerra), https://heltonyan.itch.io , licensed **CC BY 4.0** (https://creativecommons.org/licenses/by/4.0/). Files were trimmed, faded, mixed to mono, resampled to 48 kHz and normalised; the layers are mixed in game. The rest of those files are **ElevenLabs** (AI) takes made by GG. "Old-School Shonen SFX" (Helton Yan, CC BY 4.0) is also in the asset library but no file from it is used yet.
- Run 09 sound pick candidates (`proofs/sfx_pick/snd/`, built by `tools/sound/build_r9_sfx_pick.py`, every layer listed per file in `proofs/sfx_pick/data.js`) mix **"Pixel Combat"** and **"Old-School Shonen SFX"** by **Helton Yan** (CC BY 4.0, https://heltonyan.itch.io), **Kenney "Impact Sounds"** (CC0) and our **ElevenLabs** takes. Trimmed, mixed to mono, layered, resampled to 48 kHz and loudness matched. Picked files are in `audio/sfx/r9/` (`r9_<event>_01..04.wav`, the layers of each listed in `data/sfx_map.json` "pick" and `proofs/sfx_pick/data.js`), same credit.

## UI font (Run 10, 10 Nov 2026)

- **m5x7** by **Daniel Linssen** (https://managore.itch.io/m5x7), **CC0**. Drawn at its native size for all HUD, Grimoire and menu body
  text from Run 10 (lane D); it replaces m6x11, whose licence was unclear (see `docs/LICENSES.md`). Licence note in
  `assets/ui/fonts/m5x7_LICENSE.txt` (lands with lane D's merge).

## Ichor-warped enemies (Run 11 lane B, 10 Nov 2026)

- Enemy sounds (`audio/sfx/enemy/enemy_*.wav`, events `enemy_*` in `data/sfx_map.json`, source file named in each event's "pick") use
  sounds from **"Pixel Combat"** by **Helton Yan** (with Beto Bezerra), https://heltonyan.itch.io , **CC BY 4.0**
  (https://creativecommons.org/licenses/by/4.0/). Cut to at most 1.2 s with a 30 ms fade, mixed to mono, 44.1 kHz
  (`tools/enemies/make_sounds.py`).
- Enemy drawings (`assets/enemies/<id>/`) were generated for this project with **PixelLab** (our Tier 2 subscription; calls logged in
  `docs/pixellab_log_r11b.md`) and snapped to `art/palette.json` (`tools/enemies/build_enemy.py`). No pack art: the asset library has
  no enemy sheets.

## Rimefang's den brain (Run 49 lane F, 25 Nov 2026)

- Behaviour-tree composites ported (code only, changed: RefCounted, tick-counted, typed) from **bread-adventure** by **Wheafun Studio**
  (https://github.com/wheafun/bread-adventure), **Apache-2.0**, Copyright 2025 Wheafun Studio. None of its art is used.
- AI routines: **game-ai-kit** by **Adalberto Pereira** (https://github.com/boscocp/game-ai-kit), **Apache-2.0**, Copyright 2026 Adalberto Pereira
  (utility scoring, changed; see `docs/LICENSES.md`).
