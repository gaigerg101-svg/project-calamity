"""Run 13 lane E (item 4): the new-sound pick page for GG, built the Run 09 way (tools/sound/build_r9_sfx_pick.py: its layering, onset trim,
peak and loudness match are imported, not copied).

  python tools/sound/build_r13e_sfx_pick.py        renders proofs/sfx_pick_r13/snd/*.wav, data.js and checks.js

Every row is a NEW event (none of the 160 locked sounds in data/gg_locks.json is touched or replaced): the five elements across skills
and statuses, the movement one-shots (wall slide, sprint, bunny hop, skill key, float: each plays ONCE at the onset, never a loop), the
finale's Desire attacks, the beat stings, menu sounds, and the two mana-momentum cues. Three candidates (A, B, C), three variants each
(round robin in game), layered from packs we already credit in docs/LICENSES.md:
  PC = Helton Yan Pixel Combat (CC BY 4.0)   SH = Helton Yan Old-School Shonen (CC BY 4.0)   KN = Kenney Impact Sounds (CC0)
Nothing is wired: the lead picks from this page, then an event that has no sound at all may get its pick behind an F2 OFF row.
Nobody who built this can hear. The choices come from file names, lengths and levels; GG picks by ear.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
import soundfile as sf

sys.path.insert(0, str(Path(__file__).resolve().parent))
import build_r9_sfx_pick as r9  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "proofs" / "sfx_pick_r13" / "snd"
VARIANTS = 3

G_ELEM = "Elements (skills and statuses)"
G_MOVE = "Movement one-shots (once at the start, never a loop)"
G_BOSS = "The finale: Desire's attacks"
G_BEAT = "Beat stings"
G_MENU = "Menus and mana"

# (group, event, label, max ms, {cell: [[kind, name, gain dB, at ms, pitch?], ...]})
ROWS: list[tuple[str, str, str, float, dict[str, list[list]]]] = [
    (G_ELEM, "elem_fire_burst", "fire: a skill's flames burst from the floor", 700, {
        "A": [["PC", "DSGNImpt_EXPLOSION-Flare Ignite", 0, 0], ["PC", "DSGNImpt_EXPLOSION-Fire Hit", -4, 0]],
        "B": [["PC", "DSGNMisc_SKILL RELEASE-Flame Ball", 0, 0], ["PC", "DSGNImpt_EXPLOSION-Pyro Burst", -6, 20]],
        "C": [["PC", "MAGSpel_CAST-Appear Firewall", 0, 0], ["KN", "impactSoft_heavy", -10, 0]]}),
    (G_ELEM, "status_burn", "fire: a foe catches fire", 400, {
        "A": [["PC", "DSGNImpt_EXPLOSION-Small Flare", 0, 0]],
        "B": [["PC", "DSGNImpt_EXPLOSION-Smaller Flare", 0, 0], ["PC", "DSGNImpt_EXPLOSION-Scorched", -8, 10]],
        "C": [["PC", "DSGNImpt_EXPLOSION-Flare Extinguish", 0, 0]]}),
    (G_ELEM, "elem_frost_burst", "frost: ice shards burst up", 700, {
        "A": [["KN", "impactGlass_heavy", -2, 0], ["PC", "DSGNMisc_SKILL IMPACT-Glassy Sprites", 0, 5]],
        "B": [["PC", "DSGNTonl_SKILL IMPACT-Energy Crystal", 0, 0], ["KN", "impactGlass_medium", -6, 0]],
        "C": [["PC", "MAGSpel_CAST-Sharpest Summon", 0, 0], ["KN", "impactGlass_light", -6, 10]]}),
    (G_ELEM, "status_freeze", "frost: a foe freezes", 400, {
        "A": [["KN", "impactGlass_medium", 0, 0]],
        "B": [["PC", "DSGNTonl_SKILL IMPACT-Metallic Bubble", 0, 0]],
        "C": [["PC", "UIGlitch_USABLE-Glassy Click", 0, 0], ["KN", "impactGlass_light", -6, 5]]}),
    (G_ELEM, "elem_storm_burst", "storm: forked bolts strike", 700, {
        "A": [["PC", "DSGNImpt_EXPLOSION-Voltaic Blast", 0, 0]],
        "B": [["PC", "DSGNImpt_EXPLOSION-Electric Hit", 0, 0], ["SH", "ELECSprk_Anime Spark|1,2,3", -6, 10]],
        "C": [["PC", "DSGNMisc_SKILL IMPACT-Jacobs Ladder", 0, 0], ["PC", "DSGNImpt_EXPLOSION-Shimmer Electric", -6, 0]]}),
    (G_ELEM, "status_shock", "storm: a foe is shocked", 400, {
        "A": [["SH", "ELECSprk_Anime Spark|4,3,2", 0, 0]],
        "B": [["PC", "DSGNMisc_HIT-Laser Electric Zap", 0, 0]],
        "C": [["PC", "MAGSpel_CAST-Zappy Tone", 0, 0]]}),
    (G_ELEM, "elem_void_burst", "void: dark tendrils pull inward", 800, {
        "A": [["PC", "DSGNTonl_SKILL RELEASE-Dark Energy Sphere", 0, 0]],
        "B": [["PC", "MAGSpel_CAST-Hollow Spell", 0, 0], ["PC", "DSGNImpt_MELEE-Hollow Punch", -6, 30]],
        "C": [["PC", "MAGSpel_CAST-Teleport Downer", 0, 0], ["PC", "DSGNMisc_SKILL IMPACT-Energy Dissipate", -6, 20]]}),
    (G_ELEM, "status_pull", "void: a foe is dragged in", 400, {
        "A": [["PC", "DSGNMisc_MOVEMENT-Phase Swish", 0, 0]],
        "B": [["PC", "WHSH_MOVEMENT-Phase Sweeps", 0, 0]],
        "C": [["PC", "DSGNSynth_BUFF-Enemy Debuff", 0, 0]]}),
    (G_ELEM, "elem_blood_burst", "blood: a crimson crescent", 700, {
        "A": [["SH", "FGHTImpt_Anime Melee Gore|1,2,3", 0, 0], ["PC", "DSGNMisc_HIT-Gore Pierce", -6, 5]],
        "B": [["PC", "DSGNMisc_HIT-Mecha Gore Cruncher", 0, 0]],
        "C": [["KN", "impactPunch_heavy", -4, 0], ["PC", "DSGNMisc_SKILL RELEASE-Wet Splash", 0, 10]]}),
    (G_ELEM, "status_bleed", "blood: a foe starts bleeding", 400, {
        "A": [["PC", "DSGNMisc_SKILL RELEASE-Wet Splash", -2, 0]],
        "B": [["PC", "DSGNMisc_MOVEMENT-Sparkly Water", 0, 0]],
        "C": [["SH", "FGHTImpt_Anime Melee Gore|4,5,6", -2, 0], ["KN", "impactSoft_medium", -8, 0]]}),
    (G_MOVE, "wall_slide_start", "wall slide starts (one-shot)", 350, {
        "A": [["PC", "WHSH_MOVEMENT-Sand Swipe", 0, 0]],
        "B": [["PC", "FEETMisc_STEP-Boots on Sand", 0, 0], ["PC", "WHSH_MOVEMENT-Wind Sweep Swish", -10, 10]],
        "C": [["KN", "impactSoft_medium", -4, 0], ["PC", "DSGNMisc_MOVEMENT-Noise Decay", -4, 5]]}),
    (G_MOVE, "sprint_start", "sprint kicks in (one-shot)", 400, {
        "A": [["PC", "WHSH_MOVEMENT-Windy Swipy", 0, 0]],
        "B": [["PC", "DSGNSynth_BUFF-Mecha Speed Buff", -2, 0]],
        "C": [["SH", "SWSH_Anime Fly|1,2,3", 0, 0], ["PC", "FEETMisc_STEP-Hard Step", -8, 0]]}),
    (G_MOVE, "bunny_hop", "bunny hop (a jump on the landing tick)", 300, {
        "A": [["SH", "FGHTMisc_Anime Jump|1,2,3", 0, 0]],
        "B": [["PC", "DSGNMisc_MOVEMENT-Retro Jump", 0, 0]],
        "C": [["PC", "DSGNMisc_MOVEMENT-Jump Sparkle", 0, 0]]}),
    (G_MOVE, "skill_key", "the skill key (G) starts a skill", 600, {
        "A": [["SH", "MAGSpel_Anime Ability Release|1,2,3", 0, 0]],
        "B": [["PC", "MAGSpel_CAST-Strong Energy", 0, 0]],
        "C": [["PC", "MAGSpel_CAST-Skill Ready", 0, 0], ["PC", "WHSH_MOVEMENT-Simple Whoosh", -6, 20]]}),
    (G_MOVE, "float_start", "float starts (one-shot)", 450, {
        "A": [["PC", "MAGAngl_BUFF-Shimmering Winds", 0, 0]],
        "B": [["SH", "TOONWhis_Anime Falling|1,2,3", -2, 0]],
        "C": [["PC", "WHSH_MOVEMENT-Wind Shaker", -4, 0], ["PC", "SWSH_MOVEMENT-Tiny Chime", -12, 30]]}),
    (G_BOSS, "desire_tele", "Desire teleports", 500, {
        "A": [["PC", "MAGSpel_CAST-Teleport Downer", 0, 0]],
        "B": [["PC", "DSGNMisc_MOVEMENT-Phase Swish", 0, 0], ["PC", "SWSH_MOVEMENT-Sparkle Zap", -8, 10]],
        "C": [["SH", "FGHTMisc_Anime Dodge|1,2,3", 0, 0], ["PC", "MAGAngl_BUFF-Shimmer Tone", -10, 0]]}),
    (G_BOSS, "desire_fan", "Desire: a fan of shards", 500, {
        "A": [["PC", "DSGNMisc_SKILL RELEASE-Flying Blades", 0, 0]],
        "B": [["PC", "DSGNMisc_SKILL RELEASE-Thousand Needles", 0, 0]],
        "C": [["PC", "DSGNTonl_SKILL RELEASE-Ricochet 1", 0, 0], ["PC", "MAGSpel_CAST-Sharp Summon", -6, 0]]}),
    (G_BOSS, "desire_pillars", "Desire: pillars of light rise", 800, {
        "A": [["PC", "DSGNImpt_EXPLOSION-Eruption", 0, 0]],
        "B": [["PC", "MAGSpel_CAST-Appear Firewall", -2, 0], ["KN", "impactBell_heavy", -14, 0]],
        "C": [["PC", "DSGNMisc_SKILL IMPACT-Highest Laser", 0, 0], ["PC", "DSGNImpt_EXPLOSION-Thud", -4, 0]]}),
    (G_BOSS, "desire_columns", "Desire: columns fall", 800, {
        "A": [["PC", "DSGNTonl_SKILL RELEASE-Rising Lasers", 0, 0]],
        "B": [["PC", "DSGNMisc_SKILL IMPACT-Mecha White Laser", 0, 0]],
        "C": [["PC", "MAGSpel_CAST-Tube Riser", 0, 0], ["PC", "DSGNImpt_EXPLOSION-Laser Impact", -4, 80]]}),
    (G_BOSS, "desire_sunburst", "Desire: sunburst", 1000, {
        "A": [["PC", "DSGNImpt_EXPLOSION-Flare Nova", 0, 0]],
        "B": [["PC", "DSGNImpt_EXPLOSION-Magisplosion", 0, 0], ["KN", "impactBell_heavy", -12, 0]],
        "C": [["SH", "EXPLDsgn_Anime Explosion|1,2,3", 0, 0], ["PC", "MAGAngl_BUFF-Shimmer Tone", -8, 40]]}),
    (G_BOSS, "desire_dive_bomb", "Desire: dive bomb (fall, then the hit)", 700, {
        "A": [["SH", "TOONWhis_Anime Falling|4,5,3", 0, 0], ["KN", "impactPunch_heavy", -2, 200]],
        "B": [["PC", "DSGNMisc_MOVEMENT-Toon Fall", 0, 0], ["PC", "DSGNImpt_EXPLOSION-Sand Impact", 0, 150]],
        "C": [["PC", "WHSH_MOVEMENT-Mecha Energy Passby", 0, 0], ["PC", "DSGNImpt_EXPLOSION-Bass Hit", -2, 180]]}),
    (G_BOSS, "desire_wing_sweep", "Desire: wing sweep", 500, {
        "A": [["SH", "FGHTClth_Anime Swing|1,2,3", 0, 0]],
        "B": [["PC", "WHSH_MOVEMENT-Wind Sweep Swish", 0, 0]],
        "C": [["PC", "DSGNMisc_MOVEMENT-Whoosh Sweep", 0, 0], ["PC", "SWSH_MOVEMENT-Reso Swish", -8, 20]]}),
    (G_BOSS, "desire_gale", "Desire: gale (a gust that pushes)", 900, {
        "A": [["PC", "WHSH_MOVEMENT-Windy Passby", 0, 0]],
        "B": [["PC", "MAGAngl_BUFF-Healing Gusts", 0, 0], ["PC", "WHSH_MOVEMENT-Wind Shaker", -4, 50]],
        "C": [["PC", "WHSH_MOVEMENT-Mecha Cruiser Passby", 0, 0]]}),
    (G_BOSS, "desire_shard_ring", "Desire: a ring of shards", 600, {
        "A": [["PC", "DSGNMisc_SKILL IMPACT-Glassy Sprites", 0, 0]],
        "B": [["KN", "impactGlass_heavy", -4, 0], ["PC", "DSGNTonl_SKILL IMPACT-Glistening Shimmers", 0, 10]],
        "C": [["PC", "MAGSpel_CAST-Sharpest Summon", 0, 0]]}),
    (G_BOSS, "desire_debris_throw", "Desire throws debris", 600, {
        "A": [["SH", "FGHTMisc_Anime Throw|1,2,3", 0, 0], ["KN", "impactMining", -6, 0]],
        "B": [["PC", "DSGNMisc_SKILL IMPACT-Pebbles", 0, 0]],
        "C": [["KN", "impactPlank_medium", -2, 0], ["PC", "WHSH_MOVEMENT-Simple Whoosh", -4, 20]]}),
    (G_BOSS, "desire_wing_slash", "Desire: wing slash", 450, {
        "A": [["PC", "DSGNTonl_SKILL IMPACT-Swoosh Grain", 0, 0]],
        "B": [["SH", "FGHTClth_Anime Swing|4,5,1", 0, 0], ["PC", "DSGNTonl_SKILL IMPACT-Flick", -8, 10]],
        "C": [["PC", "DSGNMisc_MOVEMENT-Laser Zapswish", 0, 0]]}),
    (G_BOSS, "desire_sky_lance", "Desire: sky lance", 800, {
        "A": [["PC", "DSGNMisc_SKILL RELEASE-Mecha Laser Release", 0, 0]],
        "B": [["PC", "DSGNTonl_SKILL RELEASE-Laser Whoosh 2", 0, 0], ["PC", "DSGNImpt_EXPLOSION-Laser Impact", -4, 120]],
        "C": [["PC", "MAGSpel_CAST-Pierce", 0, 0], ["KN", "impactBell_heavy", -14, 0]]}),
    (G_BOSS, "desire_grab", "Desire grabs him", 500, {
        "A": [["SH", "FGHTImpt_Anime Melee|5,6,7", 0, 0], ["PC", "DSGNMisc_MOVEMENT-Phase Swish", -8, 0]],
        "B": [["KN", "impactSoft_heavy", 0, 0], ["PC", "MAGSpel_CAST-Hollow Spell", -10, 20]],
        "C": [["PC", "DSGNImpt_MELEE-Hollow Punch", 0, 0]]}),
    (G_BEAT, "sting_phase", "a boss changes phase", 1200, {
        "A": [["PC", "DSGNImpt_EXPLOSION-Forced Shutdown", 0, 0]],
        "B": [["KN", "impactBell_heavy", 0, 0], ["PC", "DSGNImpt_EXPLOSION-Thud", -6, 0]],
        "C": [["PC", "DSGNMisc_SKILL IMPACT-Dramatic Finish", 0, 0]]}),
    (G_BEAT, "sting_poise_break", "a poise break", 800, {
        "A": [["PC", "DSGNImpt_EXPLOSION-Forced Interruption", 0, 0]],
        "B": [["KN", "impactGlass_heavy", -2, 0], ["PC", "DSGNImpt_EXPLOSION-Bass Hit", -4, 0]],
        "C": [["PC", "DSGNMisc_SKILL IMPACT-Crunchy Energy", 0, 0]]}),
    (G_BEAT, "sting_final_blow", "the final blow on a boss", 1500, {
        "A": [["PC", "DSGNMisc_SKILL IMPACT-Dramatic Finish", 0, 0], ["KN", "impactBell_heavy", -8, 0]],
        "B": [["PC", "DSGNImpt_EXPLOSION-Mecha Core Damage", 0, 0]],
        "C": [["SH", "EXPLDsgn_Anime Explosion|4,5,6", 0, 0], ["PC", "DSGNImpt_EXPLOSION-Flare Extinguish", -6, 200]]}),
    (G_BEAT, "sting_awakening", "an awakening (aura burst)", 1500, {
        "A": [["PC", "MAGSpel_CAST-Aura Rise", 0, 0]],
        "B": [["PC", "MAGSpel_CAST-High Powering Up", 0, 0]],
        "C": [["SH", "MAGSpel_Anime Ability Ready|1,2,3", 0, 0], ["PC", "MAGSpel_CAST-Growing Strength", -6, 0]]}),
    (G_BEAT, "sting_first_weapon", "first pickup of a weapon", 1500, {
        "A": [["PC", "DSGNSynth_BUFF-Mecha Level Up", 0, 0]],
        "B": [["PC", "MAGAngl_BUFF-Effect Success", 0, 0], ["KN", "impactBell_heavy", -14, 0]],
        "C": [["PC", "MAGSpel_CAST-Complex Rise", 0, 0]]}),
    (G_BEAT, "sting_parry_boss", "a perfect parry against a boss", 600, {
        "A": [["KN", "impactBell_heavy", -2, 0], ["PC", "DSGNTonl_SKILL IMPACT-Deflected Impact", 0, 0]],
        "B": [["PC", "DSGNTonl_SKILL IMPACT-Deflected Hit", 0, 0]],
        "C": [["KN", "impactGlass_heavy", 0, 0], ["PC", "MAGAngl_BUFF-Shimmer Tone", -6, 10]]}),
    (G_BEAT, "sting_low_health", "low health (one heartbeat; at most one every 1.2 s)", 900, {
        "A": [["KN", "impactSoft_heavy", -2, 0], ["KN", "impactSoft_heavy", -6, 220]],
        "B": [["PC", "DSGNImpt_EXPLOSION-Thud", 0, 0], ["PC", "DSGNImpt_EXPLOSION-Thud", -6, 240]],
        "C": [["KN", "impactPunch_medium", -4, 0], ["KN", "impactPunch_medium", -8, 230]]}),
    (G_BEAT, "sting_finale_clash", "the finale's clash", 900, {
        "A": [["PC", "DSGNMisc_MELEE-Sword Deflect", 0, 0], ["KN", "impactBell_heavy", -8, 0]],
        "B": [["PC", "DSGNImpt_EXPLOSION-Nova Whiplash", 0, 0]],
        "C": [["PC", "DSGNImpt_EXPLOSION-Mecha Intense Hit", 0, 0], ["KN", "impactMetal_heavy", -6, 0]]}),
    (G_MENU, "grimoire_open", "the Grimoire opens (Tab)", 600, {
        "A": [["PC", "MAGSpel_CAST-Casting Buff", 0, 0]],
        "B": [["PC", "DSGNTonl_USABLE-Magic Item", 0, 0]],
        "C": [["SH", "FGHTClth_Anime Swing|2,1,5", -4, 0], ["PC", "SWSH_MOVEMENT-Tiny Chime", -10, 20]]}),
    (G_MENU, "grimoire_close", "the Grimoire closes", 400, {
        "A": [["PC", "DSGNTonl_USABLE-Magic Swipe", 0, 0]],
        "B": [["SH", "FGHTClth_Anime Swing|2,3,4", -4, 0]],
        "C": [["PC", "UIClick_INTERFACE-Rattling Click", 0, 0]]}),
    (G_MENU, "page_turn", "a Grimoire page turns", 250, {
        "A": [["SH", "FGHTClth_Anime Swing|5,4,3", -2, 0]],
        "B": [["PC", "SWSH_MOVEMENT-Bamboo Whip", -4, 0, 1.3]],
        "C": [["PC", "WHSH_MOVEMENT-Sand Swipe", 0, 0]]}),
    (G_MENU, "guide_next", "the first-time guide: next card", 200, {
        "A": [["PC", "UIGlitch_USABLE-Glassy Click", 0, 0]],
        "B": [["PC", "DSGNTonl_INTERFACE-Tonal Click", 0, 0, 1.2]],
        "C": [["PC", "UIMisc_INTERFACE-Zap Select", 0, 0]]}),
    (G_MENU, "mana_momentum", "mana paid back by a chain (soft; at most one every 0.4 s)", 300, {
        "A": [["PC", "DSGNTonl_SKILL RELEASE-Mana Sparkles", -2, 0]],
        "B": [["PC", "SWSH_MOVEMENT-Tiny Chime", 0, 0]],
        "C": [["PC", "MAGAngl_BUFF-Bonus Regen Rate", 0, 0]]}),
    (G_MENU, "free_dash_ready", "a kill refilled the dash", 500, {
        "A": [["PC", "DSGNSynth_BUFF-Mecha Speed Buff", 0, 0]],
        "B": [["PC", "MAGAngl_BUFF-Buff Pickup", 0, 0]],
        "C": [["PC", "MAGSpel_CAST-Zap Up", 0, 0]]}),
]


def check(x: np.ndarray) -> dict:
    return {"on": round(r9.onset_ms(x), 1), "pk": round(r9.peak_db(x), 1), "lu": round(r9.lufs(x), 1), "ms": int(1000 * len(x) / r9.SR),
            "clip": bool(np.abs(x).max() >= 0.999)}


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT.parent / ".gdignore").write_text("")
    page: list[dict] = []
    checks: dict[str, dict] = {}
    missing: list[str] = []
    for ri, (group, event, label, max_ms, cells) in enumerate(ROWS):
        rendered: dict[str, list[tuple[str, np.ndarray, list[str]]]] = {}
        for cell, layers in cells.items():
            try:
                for i in range(VARIANTS):
                    x, cred = r9.build(layers, i, max_ms)
                    rendered.setdefault(cell, []).append((f"{event}_{cell}_{i + 1:02d}.wav", x, cred))
            except Exception as e:  # a name or take that is not in the pack: the cell is left out and listed
                missing.append(f"{event} {cell}: {e!r}")
                rendered.pop(cell, None)
        if not rendered:
            continue
        target = float(np.median([r9.lufs(x) for v in rendered.values() for _, x, _ in v]))
        row = {"n": len(page) + 1, "group": group, "event": event, "label": label, "cells": {}}
        for cell, files in rendered.items():
            out_files = []
            for fname, x, cred in files:
                x = r9.trim_to_onset(r9.match(x, target))
                x[:48] *= np.linspace(0, 1, 48)
                sf.write(OUT / fname, x.astype(np.float32), r9.SR, subtype="PCM_16")
                y, _ = sf.read(OUT / fname, dtype="float64")
                checks[fname] = check(y)
                out_files.append({"f": "snd/" + fname, "src": cred})
            row["cells"][cell] = out_files
        page.append(row)
        print(f"{row['n']:2d} {event:22s} cells {''.join(rendered.keys())}  target {target:6.1f} LUFS")
    (OUT.parent / "data.js").write_text("// written by tools/sound/build_r13e_sfx_pick.py\nwindow.SFX_ROWS = " + json.dumps(page, indent=1) + ";\n", encoding="utf-8")
    (OUT.parent / "checks.js").write_text("window.SFX_CHECKS = " + json.dumps(checks) + ";\n", encoding="utf-8")
    bad = [k for k, c in checks.items() if c["clip"] or c["pk"] > -0.9 or c["on"] > 3.0]
    print(f"{len(page)} rows, {len(checks)} files; missing cells: {len(missing)}; files over the limits: {len(bad)}")
    for m in missing:
        print("  missing:", m)
    for b in bad[:10]:
        print("  over:", b, checks[b])


if __name__ == "__main__":
    main()
