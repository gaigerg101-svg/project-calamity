# Project Calamity

**Studio:** Studio Havoc  
**Members:** Gaige Geraci, Alex Katsnelson  
**Course:** AME 294 Games and AI, Fall 2026 (ASU)

A 2D pixel-art action platformer. Chapter 1: leave home, train in the academy yard, wake your power, and fight through a corrupted forest, the snow and a wasteland to face the Headmaster.

![Title screen](title.png)

## Play it

**Windows only. Free.**

- Download the zip from **[Releases](https://github.com/gaigerg101-svg/project-calamity/releases/latest)**
- Or play from itch.io: https://gaiger101.itch.io/project-calamity

How to run:
1. Download `ProjectCalamity_Windows_v1.1.zip` and unzip it.
2. Double-click `ProjectCalamity.exe`.
3. If Windows says "Windows protected your PC", click **More info**, then **Run anyway**. (The game isn't code-signed.)

## Controls

| Action | Keyboard + mouse | Controller |
|---|---|---|
| Move | A / D | Left stick |
| Up / down | W / S | Left stick |
| Jump | Space | A |
| Attack | Left click or J | X |
| Special | Right click or K | Y |
| Dash | Shift, L, or double-tap A / D | B |
| Parry | F | |
| Grapple | E or middle click | |
| Talk / look | Q | D-pad down |
| Switch weapon | 1 / 2 / 3 | D-pad left / up / right |
| Browse specials | Left / Right arrows | Shoulders |
| Skill tree | Tab | Back |
| Pause / map | Esc | Start |

## Trailer

**[Watch the trailer](trailer/calamity_trailer.mp4)** (60 s, real gameplay, AI-made music). Shot list and direction: [trailer/TRAILER_PLAN_V3.md](trailer/TRAILER_PLAN_V3.md).

## What we cut

See [PLAN.md](PLAN.md).

## Presentation

The showcase deck (2 Dec): [presentation/Project_Calamity_Presentation.pptx](presentation/Project_Calamity_Presentation.pptx).

## For graders: where to find each requirement

| Requirement | Where |
|---|---|
| Studio, members, title, how to play | This README (above) |
| Playable build | [Release v1.1](https://github.com/gaigerg101-svg/project-calamity/releases/tag/v1.1) (Windows zip) or [itch.io](https://gaiger101.itch.io/project-calamity) |
| AI trailer (30 to 60 s, real gameplay) | [trailer/calamity_trailer.mp4](trailer/calamity_trailer.mp4) |
| Trailer shot list, written before cutting | [trailer/TRAILER_PLAN_V3.md](trailer/TRAILER_PLAN_V3.md) |
| What we cut and why | [PLAN.md](PLAN.md) |
| Showcase presentation | [presentation/Project_Calamity_Presentation.pptx](presentation/Project_Calamity_Presentation.pptx) |
| Report and prompt archive | [REPORT.md](REPORT.md) and [PROMPT_LOG.md](PROMPT_LOG.md) |

## The AI pipeline in one table

| Craft | AI tool | What stayed human |
|---|---|---|
| Code | Claude Code | What to build next, every playtest, what to cut |
| Sprites and animation | PixelLab | The look (Dead Cells-style pixel art), rejecting off-style output |
| Music | Suno, then ElevenLabs Music | Direction per area, picking takes by ear |
| Sound effects | ElevenLabs Sound Effects | Choosing and placing each sound |
| Trailer | ElevenLabs Music, Claude Code (capture and cut scripts) | The shot list, the text on screen, the final cut |

## How it was made

Built in Godot 4 with AI tools: Claude Code wrote the code, PixelLab made sprites, Suno and ElevenLabs made the music and sound effects. People made the calls: the story, the look, what to cut, and every playtest. Full credits in the game.
