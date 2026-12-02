"""Run 15 lane B (item 4): the finale's sound pick page for GG: 2-3 candidates for each silent hook, built the Run 13 way (tools/sound/build_r13e_sfx_pick.py:
the same layering, onset trim, peak and loudness match are imported from build_r9_sfx_pick, not copied).

  python tools/sound/build_r15b_sfx_pick.py        renders proofs/sfx_pick_r15/snd/*.wav, data.js and checks.js (index.html is static)

The hooks: the 17 beat hooks of the finale's transitions (fin_*, data/beats/*.json `hook` steps), lane A's Desire hooks (dsr_*) and lane D's boots (boots_*).
Every row is a NEW event that is silent in the game today: nothing is wired, no locked sound (data/gg_locks.json) is touched or replaced. GG picks by ear.
Layers come only from packs credited in docs/LICENSES.md:
  PC = Helton Yan Pixel Combat (CC BY 4.0)   SH = Helton Yan Old-School Shonen (CC BY 4.0)   KN = Kenney Impact Sounds (CC0)
Nobody who built this can hear: the choices come from file names, lengths and levels.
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
OUT = ROOT / "proofs" / "sfx_pick_r15" / "snd"
VARIANTS = 3

G_T1 = "T1: entering the Chamber"
G_T2 = "T2: through the wall"
G_T3 = "T3: the Ledge"
G_T4 = "T4: over the edge"
G_T5 = "T5: the ground and the choice"
G_DSR = "Desire (lane A's hooks)"
G_BOOT = "The three boots (lane D's hooks)"

# (group, event, label, max length ms, {cell: [[pack, name, gain dB, delay ms(, pitch)], ...]})
ROWS: list[tuple[str, str, str, float, dict[str, list[list]]]] = [
    (G_T1, "fin_door_seal", "the door slab drops behind him and seals the hall", 1200, {
        "A": [["KN", "impactPlate_heavy", 0, 0], ["PC", "DSGNImpt_EXPLOSION-Thud", -6, 10]],
        "B": [["PC", "DSGNImpt_EXPLOSION-Mecha Engine Impact", 0, 0]],
        "C": [["KN", "impactMining", 0, 0], ["KN", "impactSoft_heavy", -4, 0]]}),
    (G_T1, "fin_shaft_open", "the one shaft of light swings onto her", 1500, {
        "A": [["PC", "MAGAngl_BUFF-Shimmer Tone", 0, 0]],
        "B": [["PC", "DSGNTonl_SKILL IMPACT-Glistening Shimmers", 0, 0]],
        "C": [["PC", "MAGSpel_CAST-Aura Rise", -2, 0]]}),
    (G_T1, "fin_organ_low", "a low swell as the hall darkens (soft, under everything)", 2000, {
        "A": [["PC", "MAGSpel_CAST-Energy Riser", -4, 0, 0.7]],
        "B": [["PC", "MAGSpel_CAST-Tube Riser", -4, 0, 0.75]],
        "C": [["PC", "MAGSpel_CAST-Complex Rise", -4, 0, 0.8]]}),
    (G_T1, "fin_wings_open", "her wings open as she turns", 900, {
        "A": [["SH", "SWSH_Anime Fly|1,2,3", 0, 0]],
        "B": [["PC", "DSGNMisc_MOVEMENT-Bats Flying", 0, 0]],
        "C": [["PC", "WHSH_MOVEMENT-Windy Swipy", 0, 0], ["SH", "FGHTClth_Anime Swing|1,2,3", -6, 30]]}),
    (G_T2, "fin_wall_crack", "the wall cracks behind her on the last parry", 700, {
        "A": [["KN", "impactMining", 0, 0], ["PC", "DSGNMisc_SKILL IMPACT-Pebbles", -6, 20]],
        "B": [["PC", "DSGNImpt_EXPLOSION-Crunching", 0, 0]],
        "C": [["KN", "impactWood_heavy", 0, 0, 0.8], ["PC", "DSGNMisc_SKILL IMPACT-Pebbles", -4, 30]]}),
    (G_T2, "fin_wall_burst", "she hits the wall and it bursts outward", 1500, {
        "A": [["PC", "DSGNImpt_EXPLOSION-Mecha Limb Explosion", 0, 0], ["PC", "DSGNMisc_SKILL IMPACT-Pebbles", -4, 80]],
        "B": [["PC", "DSGNImpt_EXPLOSION-Eruption", 0, 0]],
        "C": [["SH", "EXPLDsgn_Anime Explosion|1,2,3", 0, 0], ["KN", "impactMining", -4, 40]]}),
    (G_T2, "fin_wind_in", "the storm wind rushes in through the hole", 1500, {
        "A": [["PC", "WHSH_MOVEMENT-Wind Shaker", 0, 0]],
        "B": [["PC", "WHSH_MOVEMENT-Windy Passby", 0, 0]],
        "C": [["PC", "MAGAngl_BUFF-Shimmering Winds", 0, 0]]}),
    (G_T3, "fin_thunder_far", "far thunder in the clouds over the Ledge", 2000, {
        "A": [["PC", "DSGNImpt_EXPLOSION-Bass Hit", -2, 0, 0.6]],
        "B": [["PC", "DSGNImpt_EXPLOSION-Mecha Multiple Bangs", -4, 0, 0.6]],
        "C": [["SH", "EXPLDsgn_Anime Explosion|4,5,6", -4, 0, 0.55]]}),
    (G_T3, "fin_land_heavy", "she lands on the deck", 800, {
        "A": [["SH", "FGHTBf_Anime Land|1,2,3", 0, 0], ["KN", "impactPlate_heavy", -6, 0]],
        "B": [["PC", "DSGNImpt_EXPLOSION-Thud", 0, 0]],
        "C": [["KN", "impactSoft_heavy", 0, 0], ["PC", "DSGNImpt_EXPLOSION-Sand Impact", -4, 10]]}),
    (G_T4, "fin_hook_bite", "his hook bites into her chest", 500, {
        "A": [["KN", "impactMetal_medium", 0, 0], ["PC", "DSGNMisc_HIT-Gore Pierce", -6, 5]],
        "B": [["PC", "DSGNMisc_MELEE-Sword Parry", 0, 0]],
        "C": [["PC", "MAGSpel_CAST-Pierce", 0, 0]]}),
    (G_T4, "fin_wings_break", "her wings break", 900, {
        "A": [["KN", "impactWood_heavy", 0, 0], ["PC", "DSGNImpt_EXPLOSION-Crunchy Burst", -4, 20]],
        "B": [["PC", "DSGNMisc_SKILL IMPACT-Crunchy Energy", 0, 0]],
        "C": [["KN", "impactGlass_heavy", 0, 0], ["SH", "FGHTImpt_Anime Melee Gore|1,2,3", -6, 10]]}),
    (G_T4, "fin_ledge_break", "the whole ledge gives way", 1800, {
        "A": [["PC", "DSGNImpt_EXPLOSION-Mecha Multiple Bangs", 0, 0], ["KN", "impactMining", -4, 60]],
        "B": [["PC", "DSGNImpt_EXPLOSION-Cruncher", 0, 0], ["PC", "DSGNMisc_SKILL IMPACT-Pebbles", -4, 120]],
        "C": [["PC", "DSGNImpt_EXPLOSION-Eruption", 0, 0, 0.8]]}),
    (G_T4, "fin_cloud_rush", "the cloud streams up over them (the cut into the fall)", 1500, {
        "A": [["PC", "WHSH_MOVEMENT-Wind Sweep Swish", 0, 0, 0.8]],
        "B": [["SH", "TOONWhis_Anime Falling|1,2,3", 0, 0]],
        "C": [["PC", "WHSH_MOVEMENT-Mecha Energy Passby", -2, 0, 0.7]]}),
    (G_T5, "fin_impact_final", "the freeze: the last exchange lands", 1200, {
        "A": [["PC", "DSGNMisc_SKILL IMPACT-Dramatic Finish", 0, 0]],
        "B": [["PC", "DSGNTonl_MELEE-Sword Critical", 0, 0], ["KN", "impactBell_heavy", -10, 0]],
        "C": [["PC", "DSGNImpt_EXPLOSION-Nova Whiplash", 0, 0]]}),
    (G_T5, "fin_choice_tone", "the choice is offered (kill or spare)", 2000, {
        "A": [["KN", "impactBell_heavy", -4, 0, 0.7]],
        "B": [["PC", "MAGAngl_BUFF-Shimmer Tone", -2, 0, 0.8]],
        "C": [["PC", "MAGSpel_CAST-Skill Ready", -2, 0, 0.75]]}),
    (G_T5, "fin_last_blow", "the last blow", 1500, {
        "A": [["PC", "DSGNMisc_SKILL IMPACT-Critical Strike", 0, 0], ["KN", "impactBell_heavy", -8, 0]],
        "B": [["PC", "DSGNImpt_EXPLOSION-Mecha Intense Hit", 0, 0]],
        "C": [["SH", "FGHTImpt_Anime Melee|4,5,6", 0, 0], ["PC", "DSGNImpt_EXPLOSION-Bass Hit", -4, 0]]}),
    (G_T5, "fin_wind_out", "the wind dies as the ground comes up", 2000, {
        "A": [["PC", "WHSH_MOVEMENT-Windy Passby", -2, 0, 0.75]],
        "B": [["PC", "MAGAngl_BUFF-Healing Gusts", -2, 0]],
        "C": [["PC", "DSGNMisc_MOVEMENT-Noise Decay", -2, 0]]}),
    (G_DSR, "dsr_reach_windup", "her reach: the wind-up (her hand draws back)", 900, {
        "A": [["PC", "MAGSpel_CAST-Hollow Spell", 0, 0]],
        "B": [["PC", "MAGSpel_CAST-Teleport Downer", 0, 0]],
        "C": [["SH", "MAGSpel_Anime Ability Charge|1,2,3", -2, 0]]}),
    (G_DSR, "dsr_reach_hit", "her reach lands on him", 600, {
        "A": [["PC", "DSGNImpt_MELEE-Hollow Punch", 0, 0]],
        "B": [["KN", "impactPunch_heavy", 0, 0], ["PC", "DSGNMisc_HIT-Spell Hit", -6, 0]],
        "C": [["PC", "FGHTImpt_HIT-Strong Smack", 0, 0]]}),
    (G_DSR, "dsr_parried", "a parry staggers her (the punish window opens)", 700, {
        "A": [["PC", "DSGNTonl_SKILL IMPACT-Deflected Impact", 0, 0], ["KN", "impactBell_heavy", -10, 0]],
        "B": [["PC", "DSGNMisc_MELEE-Sword Reflect", 0, 0]],
        "C": [["PC", "DSGNTonl_SKILL IMPACT-Deflected Hit", 0, 0]]}),
    (G_DSR, "dsr_streak_heal", "three parries in a row heal him", 1200, {
        "A": [["PC", "MAGAngl_BUFF-Simple Heal", 0, 0]],
        "B": [["PC", "MAGAngl_BUFF-Bonus Regen Rate", 0, 0]],
        "C": [["PC", "MAGAngl_BUFF-Healing Gusts", 0, 0]]}),
    (G_BOOT, "boots_gale_dash", "Gale Boots: the extra air dash", 500, {
        "A": [["PC", "WHSH_MOVEMENT-Windy Swipy", 0, 0]],
        "B": [["SH", "FGHTMisc_Anime Dodge|1,2,3", 0, 0]],
        "C": [["PC", "DSGNMisc_PROJECTILE-Windy Sparkle", 0, 0]]}),
    (G_BOOT, "boots_anchor_wind", "Anchor Greaves: the slam winds up in the air", 500, {
        "A": [["PC", "DSGNMisc_MOVEMENT-Noise Sweeper", 0, 0]],
        "B": [["PC", "MAGSpel_CAST-Sphere Quick", 0, 0]],
        "C": [["SH", "FGHTClth_Anime Swing|3,4,5", 0, 0, 0.8]]}),
    (G_BOOT, "boots_anchor_slam", "Anchor Greaves: the slam and its shockwave", 900, {
        "A": [["SH", "FGHTBf_Anime Land|4,5,6", 0, 0], ["PC", "DSGNImpt_EXPLOSION-Sand Impact", -4, 0]],
        "B": [["PC", "DSGNImpt_EXPLOSION-Thud", 0, 0], ["KN", "impactPlate_heavy", -6, 0]],
        "C": [["PC", "DSGNImpt_EXPLOSION-Bass Hit", 0, 0]]}),
    (G_BOOT, "boots_veil_step", "Veilwalkers: a step on thin air", 300, {
        "A": [["PC", "DSGNTonl_STEP-Magic Step", 0, 0]],
        "B": [["PC", "DSGNMisc_STEP-Bubble Step", 0, 0]],
        "C": [["PC", "SWSH_MOVEMENT-Tiny Chime", -2, 0]]}),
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
    for group, event, label, max_ms, cells in ROWS:
        rendered: dict[str, list[tuple[str, np.ndarray, list[str]]]] = {}
        for cell, layers in cells.items():
            try:
                for i in range(VARIANTS):
                    x, cred = r9.build(layers, i, max_ms)
                    rendered.setdefault(cell, []).append((f"{event}_{cell}_{i + 1:02d}.wav", x, cred))
            except Exception as e:  # a name that is not in the pack: the cell is left out and listed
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
        print(f"{row['n']:2d} {event:20s} cells {''.join(rendered.keys())}  target {target:6.1f} LUFS")
    (OUT.parent / "data.js").write_text("// written by tools/sound/build_r15b_sfx_pick.py\nwindow.SFX_ROWS = " + json.dumps(page, indent=1) + ";\n", encoding="utf-8")
    (OUT.parent / "checks.js").write_text("window.SFX_CHECKS = " + json.dumps(checks) + ";\n", encoding="utf-8")
    bad = [k for k, c in checks.items() if c["clip"] or c["pk"] > -0.9 or c["on"] > 3.0]
    print(f"{len(page)} rows, {len(checks)} files; missing cells: {len(missing)}; files over the limits: {len(bad)}")
    for m in missing:
        print("  missing:", m)
    for b in bad[:10]:
        print("  over:", b, checks[b])


if __name__ == "__main__":
    main()
