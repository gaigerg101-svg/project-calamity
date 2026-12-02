#!/usr/bin/env python3
"""Builds proofs/index.html, the one page GG opens to review everything (kickoff 11.3).

Sections come from SECTIONS below; every GIF/PNG/MP4 under each folder is listed with a
caption from CAPTIONS (or its file name). Images show at native or whole-number scale with
`image-rendering: pixelated`, so pixels stay crisp in the browser.

Run:  python tools/make_proof_index.py
"""
from __future__ import annotations

import html
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PROOFS = ROOT / "proofs"

# Night 01: one folder per feature under proofs/n1/, shown first in this order (GG's watch order).
# Folders not listed here still appear after these, alphabetically.
N1_ORDER = [
    ("move_presets", "Movement presets (D2 Port, Crisp, Momentum)", "The three movement feels side by side. Crisp is the new default; pick one (F3 in the lab)."),
    ("move_dash", "The dash", "Double-tap left/right or the dash button: the new base evade with its trail."),
    ("hero_look_v2", "Hero v2: the look", "The hero next to the reference art, head close-ups, normal vs awakened."),
    ("hero_hair_options", "Hair options", "Every short or messy hair tried at 48 px."),
    ("hero_locomotion", "Hero v2: smooth locomotion",
     "Idle, run, turn, jumps, dash, hard land and mantle in the Crisp preset. Hurt, death, respawn and pogo drawings "
     "are checked by tests only (no video yet)."),
    ("ferrum_combo", "Ferrum: the sword", "3-hit combo with hit-stop and effects (combat lane; the attack drawings come from the art lane)."),
    ("ferrum_air_slash", "Ferrum: air slash", ""),
    ("ferrum_up_slash", "Ferrum: up slash", ""),
    ("ferrum_pogo_slash", "Ferrum: pogo down-slash", ""),
    ("ferrum_dash_slash", "Ferrum: dash slash", ""),
    ("combat_parry", "Parry and riposte", "A gold flash is the parry tell; parry the turret shot back."),
    ("combat_fx", "Hit effects per school", ""),
    ("ferrum_anim_slash_1", "Ferrum drawings: slash 1", "Onion skin with the weapon-tip trail, the pixelfx animatic next to it, the motion-check table."),
    ("ferrum_anim_slash_2", "Ferrum drawings: slash 2", ""),
    ("ferrum_anim_slash_3", "Ferrum drawings: slash 3 (lunge)", ""),
    ("ferrum_anim_air_slash", "Ferrum drawings: air slash", ""),
    ("ferrum_anim_up_slash", "Ferrum drawings: up slash", ""),
    ("ferrum_anim_pogo_slash", "Ferrum drawings: pogo slash", ""),
    ("ferrum_anim_dash_slash", "Ferrum drawings: dash slash", ""),
    ("ferrum_anim_parry_ferrum", "Ferrum drawings: parry", ""),
    ("glow_awakened", "Glow: awakened (G in the lab)", "White hair, a glowing gold streak with a stepping shine, faint gold eyes."),
    ("glow_kindled", "Glow: Kindled Edge (tier 2)", "One glowing gold line on the blade (ichor_glow)."),
    ("glow_real", "Glow in the real lab (through the F2 menu)", ""),
    ("sagitta_shots", "Sagitta: the bow", "Tap shot, held full draw, air shot, down-air recoil shot, backstep shot (teal)."),
    ("sagitta_fx", "Sagitta effects", ""),
    ("arcanum_casts", "Arcanum: bare-hand magic", "Alternating-hand bolts, mana and fizzle, sigil burst, air hover, down-air bolt (violet-blue)."),
    ("arcanum_burst", "Arcanum: the sigil burst", "The ring grows over 0.43 s and hits each body once, when the ring reaches it."),
    ("arcanum_fx", "Arcanum effects", ""),
    ("combat_balance", "Type balance (DPS bot)", "Damage per second per type from scripted tapes; see docs/design/TYPES_BALANCE.md."),
    ("lab_menu", "F2 lab menu", "Toggle every relic, pick the weapon for slot A and B, tier, awakened."),
    ("relic_rampart", "Rampart Sigil (the ram dash)", "Invincible dash that blocks shots, breaks cracked walls and bumps dummies."),
    ("relic_sigh", "Bottled Sigh (double jump) + the unlock ceremony", ""),
    ("relic_grapple", "Leviathan Line (grapple) + the combo strip", "Hook, pull, slingshot release; then dash-jump into a slingshot into a double jump."),
    ("relic_wings", "Ichor Wings (prototype)", ""),
]
# Day 01 (the polish day): shown above Night 01, in GG's watch order. Unlisted d1 folders follow alphabetically.
D1_ORDER = [
    ("enemy_grunt", "An enemy that fights back: the grunt", "Telegraph, swing, recover; the hero trades hits and parries."),
    ("enemy_caster", "The caster enemy", "Slow shots you can parry, reflect or dash through."),
    ("hitfeel", "Hit feel: flash, knockback, shake, sparks, sounds", "The same fight before and after."),
    ("move_tour", "Movement tour on Classic (60 s)", "Run, step-up, jumps, grapple, a knockback, the menu."),
    ("move_classic", "Classic movement (the new default, Terraria-like)", "Run ramp, held-jump rise, the lab tour on Classic next to Crisp."),
    ("combat_hold_repeat", "Hold to repeat: every weapon", "Each weapon with its button held for 3 s; attacks never push the hero."),
    ("ferrum_anim_loop", "Ferrum held: 1, 2, 3, 1, 2", "The sword combo looping while the button is held."),
    ("fx_ferrum_fit", "Sword effects on the blade", "Each Ferrum effect drawn over the blade path."),
    ("ferrum_anim_slash_1", "Ferrum drawings: slash 1", ""),
    ("ferrum_anim_slash_2", "Ferrum drawings: slash 2", ""),
    ("ferrum_anim_slash_3", "Ferrum drawings: slash 3 (in place)", ""),
    ("ferrum_anim_air_slash", "Ferrum drawings: air slash", ""),
    ("ferrum_anim_up_slash", "Ferrum drawings: up slash", ""),
    ("ferrum_anim_pogo_slash", "Ferrum drawings: pogo slash", ""),
    ("ferrum_anim_dash_slash", "Ferrum drawings: dash slash", ""),
    ("sagitta_anim_quick_shot", "The bow: quick shot", ""),
    ("sagitta_anim_draw", "The bow: draw and hold", ""),
    ("sagitta_anim_air_draw", "The bow: air shot", ""),
    ("sagitta_anim_down_shot", "The bow: down shot", ""),
    ("sagitta_anim_backstep_shot", "The bow: low shot in place", "Down + attack on the ground: a planted crouch, no hop."),
    ("sagitta_anim_heavy_shot", "The bow: charged shot", ""),
    ("sagitta_anim_parry_sagitta", "The bow: parry", ""),
    ("sagitta_anim_loop", "The bow held: repeating shots", ""),
    ("arcanum_anim_loop", "Magic held: bolts from alternating hands", ""),
    ("arcanum_anim_bolt_l", "Magic: bolt (left hand)", ""),
    ("arcanum_anim_bolt_r", "Magic: bolt (right hand)", ""),
    ("arcanum_anim_sigil_burst", "Magic: sigil burst", ""),
    ("arcanum_anim_down_bolt", "Magic: down bolt", ""),
    ("hero_anim_locomotion", "Run, stop and turn drawings on Classic", "Run pops fixed; the stop and turn show the slide."),
    ("hero_anim_hurt", "Hurt drawings", ""),
    ("move_step_hurt", "Step-up and hurt knockback", "Walk up a 16 px step without jumping; a hit knocks the hero back."),
    ("camera_polish", "Camera: look-ahead and screen shake", "Whole pixels only; shake strength in Options."),
    ("move_course", "Movement course times per preset", ""),
    ("umbra_moves", "Umbra: twin daggers (stand-in drawings)", "Hold for a flurry every 11 frames; dash-through, dive stab, up attack."),
    ("combat_accessories", "Showcase accessories: Mirror-Tongue Brooch and Open Vial", ""),
    ("menu_playtest", "The playtest menu", "Esc or F2: movement, weapons, relics and accessories, cheats, world, options."),
    ("relic_grapple_classic", "Grapple on Classic (E)", ""),
    ("art_cell80", "Hero cell 80 px wide", "Every Ferrum drawing in its 80 x 64 cell."),
]
D1_LEAD = ("Day 01 (the polish day): Terraria-like movement, attacks that never push the hero, hold to repeat, the playtest "
           "menu, and the drawings that make the bow and the other weapons visible.")
N1_LEAD = ("Night 01 (the feel night). Every folder has the clip (MP4 60 fps at x3, GIF preview), a filmstrip, and "
           "where it applies the motion-check table (numbers that prove the motion; vision cannot judge motion).")

D2_ORDER = [
    ("b4", "Build 4 (v3-d2-b4): always aiming, air + landing, speed juice, magic with the hands up",
     "Hard land, run with afterimages and step dust, sword at 4 mouse angles, jump with the apex float and an air cast, "
     "casts on the ground behind him, idle breathing. The upper body points at the mouse all the time."),
    ("b3", "Build 3 (v3-d2-b3): the sword aims at the mouse",
     "Slash 1-3 from the pixelfx sword-combo poses at 16 aim angles on the running legs; he faces the pointer; hit boxes come "
     "from the drawn blade; the red arcs are turned to the aim. On the ground the lowest aim is 54 deg down, in the air all 16."),
    ("b2", "Build 2 (v3-d2-b2): Morcant in the game",
     "Idle, run, running jump, run back, hop in the movement lab (Crisp). Legs and upper body are two layers; attacks keep "
     "the locomotion drawings until Build 3."),
    ("look", "Look decision: Morcant at 48 px",
     "One still sheet: standing, the 8-drawing run, the sword at 16 aim angles. The GIF shows the run in motion at the "
     "game's x3 size. GG says go, or what to change."),
]

N2_LEAD = ("Night 02 (feel, four weapons, two bosses, light). Start with the final reel, then each build. Every folder below "
           "has contact sheets or stills; motion is judged by GG from the reels and by playing (lab doors: 1 Bright, 2 Rain, "
           "3 Dark, 4 Golem, 5 Desire; Q opens a door; F2 has every number).")
N2_ORDER = [
    ("final", "Final reel (v3-n2-final)", "Everything the night built, one labelled segment per feature."),
    ("builds", "Builds 1-3 (v3-n2-b1 .. b3)", "The 2-hour builds: hero tour, the Golem fight and plea, the world reel."),
    ("a1", "A1 hero animation pass", "Pose tables in data/anim/hero_locomotion.json; weapon away when not attacking; light skin."),
    ("a2", "A2 keys, mana, HUD, grapple, skills", "LMB attack, RMB special, hold-to-repeat mana, Tab skill tree."),
    ("a3", "A3 parry v2", "Perfect / late / whiff windows, sword cross-guard, magic palm ward."),
    ("a4", "A4 bow, daggers, laser-bolt magic, specials", "Sagitta, Umbra, Arcanum beam, Ferrum dash strike."),
    ("b1", "B1 light core and the light rooms", "Banded lights, rim shader, Bright / Rain / Pitch-black rooms."),
    ("b2", "B2 the Ichor Golem (The Castoff)", "Pose tables data/anim/boss_golem_*.json, attacks, the plea."),
    ("b3", "B3 Desire", "Pose tables data/anim/boss_desire_*.json, feather fan, halo pillars, time stop."),
    ("b4", "B4 world polish", "Desire readable, dark-room lights, time-stop beat, rain clipping, name cards."),
    ("b5", "B5 fight length and doors", "Bot fight times, door plates, telegraph stills."),
]

R3_LEAD = ("Run 03 (motion, flow, weapon tiers, bosses with intent). Start with the final reel, then each build. Anything to "
           "judge by look has an F2 A/B switch (new is ON). Lab doors: 1 Bright, 2 Rain, 3 Dark, 4 Golem, 5 Desire, 6 Worm.")
R3_ORDER = [
    ("final", "Final reel (v3-r3-final)", "One labelled segment per feature."),
    ("builds", "Builds (v3-r3-b1, b2)", "The 2-hour builds, one short GIF each."),
    ("a1", "A1 air legs, dash, awakened look", "Pose tables data/anim/hero_*; 3 dash effects on F2 DASH FX; AWAKENING 0-6."),
    ("a2", "A2 flow pass, hit feel, reach, blink", "Choppiness numbers, hit-stop by weapon, SHOW REACH, umbra blink."),
    ("a3", "A3 grapple v2, full beam", "Terraria grapple (momentum on release), beam to the first wall."),
    ("a4", "A4 weapon tiers", "8 tiers per weapon; tier 4 big change."),
    ("a5", "A5 accessories", "Sigh, Line, Wings, Rampart, Brooch."),
    ("b1", "B1 menus", "Esc pause for players, F2 in 6 sections, mouse."),
    ("b2", "B2 Desire with intent", "Gold shield phase, airborne phase 2."),
    ("b3", "B3 the Golem tone pass", "Old vs new skin."),
    ("b4", "B4 the Veinwyrm", "Worm boss."),
]

R6_LEAD = ("Run 06 overnight (the whole hero fluid on the ground and in the air: two body layers, aim only when aimed, the dash look, "
           "grapple, loadout + alternates + accessories, the grimoire skill tree, test mode). Start with builds/ (one short GIF per build), "
           "then hero/ (MP4s at 1x and 3x). Every new thing has an F2 OLD/NEW switch.")
R5_LEAD = ("Run 05 (the polished first attack on the PixelLab body, arcs + finishers, sounds on the frame, aim + projectiles, upgrade paths). "
           "GG picks the sword hit 1 take on sword1.html first. The new body is behind F2 BODY > HERO BODY NEW (OFF until GG says reopen).")
R4B_LEAD = ("Run 04B (animation method, new sounds, bosses). GG decides the hero's body source on run.html first. "
            "Builds have one short GIF each; every look/feel change has an F2 OLD/NEW switch.")
R4B_ORDER = [
    ("run.html", "Run comparison: rig vs PixelLab (GG picks)", ""),
    ("builds", "Builds (v3-r4-b1 ...)", "One short GIF per 2-hour build."),
    ("menu", "Cheat menu and window fix (B6)", ""),
    ("a5", "Dash gold off, no red box (A5)", ""),
]

SECTIONS = [
    ("p2_hero", "Session 02: the baked hero",
     "One hero baked from 3D (Quaternius CC0 parts) to real 1:1 pixels, painted with pixelfx's light, tones and ink. "
     "Idle, run, rise, fall, land and roll now play in the movement lab instead of the block."),
    ("p1_movement", "Checkpoint A: movement lab",
     "Greybox lab with a 16x48 stand-in hero. Every clip is a scripted input tape played at exactly 60 frames per "
     "second; the same tapes are automated tests. Judge the feel here, then play it yourself "
     "(init.ps1, F1 opens the tuning panel)."),
    ("p2_palette", "Palette proposal", "32 master colours (hero, enemies, attacks, pickups, UI) and 64 background colours in biome ramps."),
    ("p2_bg", "Background pipeline", "Demo 2 paintings converted to true pixel art: whole-number downscale, value levels, biome gradient map, mode filter, lint."),
    ("p2_fx", "pixelfx effects", "Native pixel effect sheets from pixelfx, imported into Godot SpriteFrames with their act timing."),
]

CAPTIONS = {
    "b4_tour": "In game (x2, 30 fps): hard land, running slashes at 3 aims with afterimages, jump + float + air cast, ground casts, a slash behind him, idle",
    "sword_aim": "In game (x2, 30 fps): running slashes up / level / down, an air slash aimed down, standing slashes behind him",
    "rig_tour": "In game (x2, 30 fps): idle, run, running jump, land, run left, hop",
    "hero_look_sheet": "Look sheet: idle, sword in hand, in-game size, 8-drawing run (foot-locked), sword at 16 angles",
    "hero_look_sheet_run": "The run at x3 (30 fps): idle, then running on a floor that scrolls at Crisp speed",
    "hero_tour_x3": "21 s tour with the new hero (x3): run, skid, hops, climb, one-way, roll, pogo",
    "hero_v1_strips_x4": "All 21 drawings at x4 with sockets (feet, hands, weapon tip, head, chest)",
    "awakened_vs_normal_x5": "Stretch: normal vs awakened (white hair, glowing gold streak), no re-bake",
    "awakened_head_x8": "Awakened head at x8: the gold streak",
    "idle_vs_refs_x6": "Idle at x6 next to the style refs",
    "lab_03_climb": "Climb clip with the new hero (filmstrip)",
    "sheet_Idle_Loop": "Pick sheet: Idle_Loop at 12 fps steps", "sheet_Sprint_Loop": "Pick sheet: Sprint_Loop (the run)",
    "sheet_Jog_Fwd_Loop": "Pick sheet: Jog_Fwd_Loop (not used: too slow for 208 px/s)", "sheet_Roll": "Pick sheet: Roll",
    "sheet_Jump_Start": "Pick sheet: Jump_Start (rise)", "sheet_Jump_Loop": "Pick sheet: Jump_Loop (fall)",
    "sheet_Jump_Land": "Pick sheet: Jump_Land (land)",
    "lab_tour": "Full tour (36 s): all 11 clips back to back",
    "01_run_skid": "Run, skid turn, tiny taps (2-frame taps move about 7 px)",
    "02_hops": "Short hop (tap), full hop (hold), cut jump (let go early)",
    "03_climb": "Running jumps onto pillars, auto mantle onto the 6-tile pillar",
    "04_gaps": "Gaps of 3, 5 and 6 tiles: short hop, full hop, edge jump",
    "05_oneway": "One-way platform tower, then down + jump drops through",
    "06_headbump": "Jump into a 1-tile hole off-centre: corner correction slides you through",
    "07_roll": "Rolls hop 3 px ledge lips; running back steps over them",
    "08_pogo": "Pogo (down + attack in the air) off two lanterns across a spike pit",
    "09_hazard": "Spikes cost 1 HP and respawn you on the last safe ground",
    "10_platforms": "Moving platform, then a lift that waits for you",
    "11_longfall": "Drop through the high bridge; hold down to fast fall",
}

CSS = """
:root { --bg:#14121a; --fg:#ece8e0; --muted:#9a94a6; --card:#1d1a25; --line:#2e2a38; --accent:#f2c14e; }
@media (prefers-color-scheme: light) { :root:not([data-theme="dark"]) { --bg:#f4f1ea; --fg:#1d1a25; --muted:#5e5868; --card:#fff; --line:#ddd6ca; --accent:#9e6a00; } }
* { box-sizing: border-box; }
body { margin:0; background:var(--bg); color:var(--fg); font:15px/1.5 system-ui, sans-serif; padding:16px; }
h1 { margin:0 0 4px; font-size:22px; } h2 { margin:32px 0 6px; font-size:18px; color:var(--accent); }
p.lead { color:var(--muted); margin:0 0 12px; max-width:70ch; }
.grid { display:grid; grid-template-columns:repeat(auto-fill, minmax(min(100%, 420px), 1fr)); gap:14px; }
figure { margin:0; background:var(--card); border:1px solid var(--line); border-radius:8px; padding:8px; }
figure img, figure video { width:100%; height:auto; image-rendering:pixelated; display:block; background:#000; }
figcaption { font-size:13px; color:var(--muted); margin-top:6px; }
figcaption a { color:var(--fg); }
"""


def render(parts: list[str], folder: str, title: str, lead: str) -> None:
    d = PROOFS / folder
    if not d.exists():
        return
    files = sorted(p for p in d.iterdir() if p.suffix in (".gif", ".png", ".mp4", ".md"))
    if not files:
        return
    parts.append(f"<h2>{html.escape(title)}</h2><p class='lead'>{html.escape(lead)}</p><div class='grid'>")
    stems: dict[str, list[Path]] = {}
    for f in files:
        stem = f.stem.replace("_filmstrip", "").replace("_x3", "").replace("_x8", "").replace("_x4", "")
        stems.setdefault(stem, []).append(f)
    first = ["lab_tour", "tour", "hero_tour_x3", "hero_v1_strips_x4", "awakened_vs_normal_x5", "awakened_head_x8", "idle_vs_refs_x6"]
    order = sorted(stems, key=lambda s: (first.index(s) if s in first else len(first), s))
    for stem in order:
        group = stems[stem]
        cap = CAPTIONS.get(stem, stem.replace("_", " "))
        gif = next((g for g in group if g.suffix == ".gif"), None)
        png = next((g for g in group if g.suffix == ".png" and "_filmstrip" not in g.name), None)
        film = next((g for g in group if "_filmstrip" in g.name), None)
        mp4 = next((g for g in group if g.suffix == ".mp4"), None)
        show = gif or png or film
        links = []
        if mp4:
            links.append(f"<a href='{folder}/{mp4.name}'>MP4 60 fps</a>")
        if film and show is not film:
            links.append(f"<a href='{folder}/{film.name}'>filmstrip</a>")
        for g in group:
            if g not in (show, mp4, film):
                links.append(f"<a href='{folder}/{g.name}'>{html.escape(g.name)}</a>")
        media = f"<img loading='lazy' src='{folder}/{show.name}' alt='{html.escape(cap)}'>" if show else ""
        parts.append(f"<figure>{media}<figcaption>{html.escape(cap)}"
                     f"{'<br>' + ' · '.join(links) if links else ''}</figcaption></figure>")
    parts.append("</div>")


def main() -> int:
    parts = ["<!doctype html><html lang='en'><head><meta charset='utf-8'>",
             "<meta name='viewport' content='width=device-width, initial-scale=1'>",
             "<title>Calamity Proofs</title><style>", CSS, "</style></head><body>",
             "<h1>Project Calamity: Demo 3 proofs</h1>",
             "<p class='lead'>Everything that moves waits for GG's OK. MP4s are 60 fps at 3x (open them for true feel); "
             "GIFs are 30 fps previews. Filmstrips show key frames with the hero's path as a yellow dotted trail.</p>"]
    if (PROOFS / "fx_pick" / "index.html").exists():
        parts.append("<h2>Run 08</h2><p class='lead'>Look, pick, plan. <a href='fx_pick/index.html'>The effects pick page</a>: "
                     "37 game events, 3 candidates each, the lead's picks starred; GG ticks. "
                     "Audit crops: docs/reports/run08/crops. Report: docs/reports/V3_RUN_08.md.</p>")
    r7 = PROOFS / "r7"
    if r7.exists():
        parts.append("<h2>Run 07</h2><p class='lead'>Sword + magic animation, one full body per tick, one sword drawing. "
                     "Contact sheets only (no videos this run): every drawing at 3x with its tick and sword angle. "
                     "What to press: docs/reports/V3_RUN_07.md.</p>")
        for d in sorted(p for p in r7.iterdir() if p.is_dir()):
            render(parts, f"r7/{d.name}", "lane " + d.name.upper(), "")
    r6 = PROOFS / "r6"
    if r6.exists():
        parts.append(f"<h2>Run 06</h2><p class='lead'>{html.escape(R6_LEAD)}</p>")
        for page in sorted(r6.glob("*.html")):
            parts.append(f"<p><a href='r6/{page.name}'>{html.escape(page.name)}</a></p>")
        for d in sorted(p for p in r6.iterdir() if p.is_dir()):
            render(parts, f"r6/{d.name}", d.name.replace("_", " "), "")
    r5 = PROOFS / "r5"
    if r5.exists():
        parts.append(f"<h2>Run 05</h2><p class='lead'>{html.escape(R5_LEAD)}</p>")
        for page in sorted(r5.glob("*.html")):
            parts.append(f"<p><a href='r5/{page.name}'>{html.escape(page.name)}</a></p>")
        for d in sorted(p for p in r5.iterdir() if p.is_dir()):
            render(parts, f"r5/{d.name}", d.name.replace("_", " "), "")
    r4b = PROOFS / "r4b"
    if r4b.exists():
        parts.append(f"<h2>Run 04B</h2><p class='lead'>{html.escape(R4B_LEAD)}</p>")
        for page in sorted(r4b.glob("*.html")):
            parts.append(f"<p><a href='r4b/{page.name}'>{html.escape(page.name)}</a></p>")
        for d in sorted(p for p in r4b.iterdir() if p.is_dir()):
            render(parts, f"r4b/{d.name}", d.name.replace("_", " "), "")
    r3 = PROOFS / "r3"
    if r3.exists():
        parts.append(f"<h2>Run 03</h2><p class='lead'>{html.escape(R3_LEAD)}</p>")
        listed_r3 = [f for f, _, _ in R3_ORDER]
        for f, title, lead in R3_ORDER:
            if (r3 / f).exists():
                render(parts, f"r3/{f}", title, lead)
        for d in sorted(p for p in r3.iterdir() if p.is_dir() and p.name not in listed_r3):
            render(parts, f"r3/{d.name}", d.name.replace("_", " "), "")
    n2 = PROOFS / "n2"
    if n2.exists():
        parts.append(f"<h2>Night 02</h2><p class='lead'>{html.escape(N2_LEAD)}</p>")
        listed_n2 = [f for f, _, _ in N2_ORDER]
        for f, title, lead in N2_ORDER:
            if (n2 / f).exists():
                render(parts, f"n2/{f}", title, lead)
        for d in sorted(p for p in n2.iterdir() if p.is_dir() and p.name not in listed_n2):
            render(parts, f"n2/{d.name}", d.name.replace("_", " "), "")
    d2 = PROOFS / "d2"
    if d2.exists():
        parts.append("<h2>Day 02</h2><p class='lead'>The hero rebuilt on pixelfx's fighter (Node renders, no Godot yet).</p>")
        for f, title, lead in D2_ORDER:
            render(parts, f"d2/{f}", title, lead)
    d1 = PROOFS / "d1"
    if d1.exists():
        parts.append(f"<h2>Day 01</h2><p class='lead'>{html.escape(D1_LEAD)}</p>")
        listed_d1 = [f for f, _, _ in D1_ORDER]
        for f, title, lead in D1_ORDER:
            render(parts, f"d1/{f}", title, lead)
        for d in sorted(p for p in d1.iterdir() if p.is_dir() and p.name not in listed_d1):
            render(parts, f"d1/{d.name}", d.name.replace("_", " "), "")
    n1 = PROOFS / "n1"
    if n1.exists():
        parts.append(f"<h2>Night 01</h2><p class='lead'>{html.escape(N1_LEAD)}</p>")
        listed = [f for f, _, _ in N1_ORDER]
        for f, title, lead in N1_ORDER:
            render(parts, f"n1/{f}", title, lead)
        for d in sorted(p for p in n1.iterdir() if p.is_dir() and p.name not in listed):
            render(parts, f"n1/{d.name}", d.name.replace("_", " "), "")
    for folder, title, lead in SECTIONS:
        render(parts, folder, title, lead)
    parts.append("</body></html>")
    (PROOFS / "index.html").write_text("\n".join(parts), encoding="utf-8", newline="\n")
    print(f"wrote proofs/index.html")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
