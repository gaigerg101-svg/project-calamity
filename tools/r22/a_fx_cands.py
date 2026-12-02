#!/usr/bin/env python3
"""Run 22 lane A (item 2, GG_WANTS A11/F5): three ring-less BIG burst candidates for the combo's last hit and the charged shot, judged next to the hero.

  python tools/r22/a_fx_cands.py [--render] [--weapon ferrum|arcanum|sagitta]

--render: pixelfx game-export of each candidate into assets/wip/fx/r22a_big_<L>/ (palette of the weapon's ramp, 5 aim angles, a 1 px ink outline), then
the sheet proofs/r22/a/fx_pick/big_burst_<weapon>.png: for each candidate (A star, B fan, C blunt) and K (the streak star the game shows now), frames 0..7 at 2x on the plain stage
next to the hero at his hit-3 contact drawing (his tick from the Run 22 moves audit). The pick is by eye; the winner goes to data/fx_picks.json (row r22a_big_burst).
"""
from __future__ import annotations

import json
import subprocess
import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "r20"))
sys.path.insert(0, str(ROOT / "tools" / "r21"))
from spark_cands import outline, frames_of  # noqa: E402
import e_strip  # noqa: E402

PIXELFX = ROOT / "tools" / "pixelfx"
WIP = ROOT / "assets" / "wip" / "fx"
OUT = ROOT / "proofs" / "r22" / "a" / "fx_pick"
RAMPS = {
    "ferrum": ["#2a0510", "#4e1030", "#9a1d3c", "#e0314a", "#e8823a", "#ff7a66", "#f8f2e0", "#ffffff"],
    "arcanum": ["#1a1240", "#2e2273", "#5b47c9", "#8f80f0", "#b0a4ff", "#d0c8ff", "#f8f2e0", "#ffffff"],
    "sagitta": ["#06222a", "#0c3f4c", "#14808a", "#2ed0be", "#5fe6cc", "#9af5dc", "#f8f2e0", "#ffffff"],
}
CANDS = {
    "A": {"effect": "calamity/big-hit", "extra": {"shape": "star", "height": 12, "spark": 0.3}, "why": "the crit starburst without its ring: jagged star, lens flare, sparks, shards"},
    "B": {"effect": "calamity/big-hit", "extra": {"shape": "fan", "height": 12, "spark": 0.3}, "why": "a forward fan of long rays (a cut going through), sparks, shards"},
    "C": {"effect": "impacts/blunt-hit", "extra": {"height": 0}, "why": "pixelfx's heavy thud: a white-hot blob, inked wedges, a puff of dust, clods"},
}
BOW = {
    "A": {"effect": "impacts/bullet-impact", "extra": {"height": 0}, "why": "a puncture: a hot half-star, sparks sprayed back in a cone, grit, chips that fall"},
    "B": {"effect": "impacts/hit-spark", "extra": {"height": 0}, "why": "the upstream everyday hit: a lopsided cross flare with one long ray round a white diamond core, then chips"},
    "C": {"effect": "calamity/hit-spark", "extra": {"height": 14, "spark": 0.5, "seed": 29}, "why": "the streak star again with a wider spray and another seed (the cheap third)"},
}
INK_ANGLES = "-90,-45,0,45,90"


def render(letter: str, c: dict, weapon: str, tag: str = "big") -> None:
    pal = RAMPS[weapon]
    out = WIP / f"r22a_{tag}_{letter}_{weapon}"
    out.mkdir(parents=True, exist_ok=True)
    opts = {"palette": pal, **c["extra"]}
    snap = f"{weapon},white"
    cmd = ["node", "tools/game-export.mjs", c["effect"], "--name", f"r22a_{tag}_{letter}_{weapon}", "--out", str(out), "--opts", json.dumps(opts), "--angles", INK_ANGLES if tag == "big" else "0",
           "--angle-opt", "aim", "--snap", snap, "--ramp", weapon, "--max", "192", "--pad", "1", "--fps", "30", "--tail-min", "12"]
    r = subprocess.run(cmd, cwd=PIXELFX, capture_output=True, text=True)
    print(letter, c["effect"], "rc", r.returncode, r.stderr.strip()[-300:])
    meta = json.loads((out / f"r22a_{tag}_{letter}_{weapon}.json").read_text(encoding="utf-8"))
    outline(out / f"r22a_{tag}_{letter}_{weapon}.png", meta)


def hero_tile(bow: bool = False) -> Image.Image:
    rows = json.load(open(ROOT / "proofs" / "r22" / "a" / "audit_v3.json", encoding="utf-8"))["rows"]
    if bow:
        k = next(i for i, r in enumerate(rows) if r["anim"] == "bow_loose" and r["fr"] >= 1)  # the shot leaving
    else:
        k = next(i for i, r in enumerate(rows) if r["anim"] == "sword_hit3" and r["fr"] == 3)  # the contact drawing of hit 3
    t = e_strip.tile(rows[k])
    return Image.fromarray(t)


def sheet(weapon: str, tag: str = "big", cands: dict | None = None) -> None:
    cands = cands or CANDS
    OUT.mkdir(parents=True, exist_ok=True)
    rows = []
    for letter in cands:
        d = WIP / f"r22a_{tag}_{letter}_{weapon}"
        rows.append((letter, d / f"r22a_{tag}_{letter}_{weapon}.png", d / f"r22a_{tag}_{letter}_{weapon}.json", cands[letter]["effect"]))
    cur = ROOT / "assets" / "approved" / "fx" / f"hit_r21_{weapon}_b"
    rows.append(("K", cur / f"hit_r21_{weapon}_b.png", cur / f"hit_r21_{weapon}_b.json", "now: the streak star"))
    t0 = hero_tile(tag == "bow").convert("RGBA")
    base = Image.new("RGBA", (t0.width + 48, t0.height), (27, 31, 51, 255))  # room on the right for the burst
    base.paste(t0, (0, 0))
    ImageDraw.Draw(base).line((0, -Y0, base.width, -Y0), fill=(58, 63, 92, 255))
    S = 2
    nf = 8
    cw, ch = base.size
    img = Image.new("RGB", (nf * (cw * S + 2) + 4, len(rows) * (ch * S + 16) + 4), (12, 12, 16))
    dr = ImageDraw.Draw(img)
    for ri, (letter, png, js, eff) in enumerate(rows):
        if not png.exists():
            continue
        fr, pv = frames_of(png, js, "a000")
        for k in range(nf):
            fi = min(k, len(fr) - 1)
            cell = base.copy()
            at = (-X0 + 36, -Y0 - 28)  # the contact point: 36 px in front of his feet, 28 up
            cell.alpha_composite(fr[fi], (at[0] - pv[0], at[1] - pv[1]))
            big = cell.convert("RGB").resize((cw * S, ch * S), Image.NEAREST)
            x = 4 + k * (cw * S + 2)
            y = 4 + ri * (ch * S + 16)
            img.paste(big, (x, y + 14))
            dr.text((x + 2, y), f"{letter} f{fi} {eff}", fill=(230, 230, 230))
    p = OUT / f"{tag}_burst_{weapon}.png"
    img.save(p)
    (OUT / f"candidates_{tag}.json").write_text(json.dumps({k: {"effect": v["effect"], "why": v["why"]} for k, v in cands.items()}, indent=1), encoding="utf-8")
    print("sheet", p.relative_to(ROOT), img.size)


X0, Y0 = e_strip.X0, e_strip.Y0


def main() -> int:
    weapon = "ferrum"
    if "--weapon" in sys.argv:
        weapon = sys.argv[sys.argv.index("--weapon") + 1]
    tag, cands = ("bow", BOW) if "--set" in sys.argv and sys.argv[sys.argv.index("--set") + 1] == "bow" else ("big", CANDS)
    if "--render" in sys.argv:
        for letter, c in cands.items():
            render(letter, c, weapon, tag)
    sheet(weapon, tag, cands)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
