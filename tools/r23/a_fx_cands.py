#!/usr/bin/env python3
"""Run 23 lane A: three candidates for a new LOOK, judged by eye next to the hero (the Run 22 a_fx_cands method).

  python tools/r23/a_fx_cands.py --set block [--render]            the blocked read: a steel spark on a guarded front
  python tools/r23/a_fx_cands.py --set big --weapon ferrum [--render]   the big hit per weapon (its own shape)

--render: pixelfx game-export of each candidate into assets/wip/fx/r23a_<set>_<L>_<pal>/ (palette snapped to the ramp, 5 aim angles, a 1 px ink
outline). Then the sheet proofs/r23/a/fx_pick/<set>_<pal>.png: for each candidate, frames 0..9 at 2x next to the hero at his hit-1 contact
drawing (the tick from the scratch moves audit, `--audit`). An existing approved sheet may be a candidate ("approved": id).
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
APPROVED = ROOT / "assets" / "approved" / "fx"
OUT = ROOT / "proofs" / "r23" / "a" / "fx_pick"
AUDIT = Path(r"C:\Users\gaige\AppData\Local\Temp\claude\521cbeb8334c65a5\2b4ee700-40a3-4958-81a6-a67c6b92a4d7\scratchpad\audits\audit_after_base.json")
RAMPS = {
    "steel": ["#2e2742", "#4a4166", "#766c98", "#b5b4d0", "#d0c8ff", "#f8f2e0", "#ffffff"],
    "ferrum": ["#2a0510", "#4e1030", "#9a1d3c", "#e0314a", "#ff7a66", "#f8f2e0", "#ffffff"],
    "arcanum": ["#1a1240", "#2e2273", "#5b47c9", "#8f80f0", "#b0a4ff", "#d0c8ff", "#f8f2e0", "#ffffff"],
    "sagitta": ["#06222a", "#0c3f4c", "#14808a", "#2ed0be", "#5fe6cc", "#9af5dc", "#f8f2e0", "#ffffff"],
}
SETS = {
    "parry": {  # leftover 5: the perfect parry's flash one step bigger (calamity/parry-flash, the Run 11 recipe at a bigger scale; rendered by hand, see ITER_A)
        "K": {"approved": "parry_flash_r11", "why": "now: scale 0.28, 8 sparks, cell 22x24"},
        "A": {"wip": "r23a_parry_A", "label": "scale 0.36", "why": "scale 0.36, 10 sparks, cell 24x24"},
        "B": {"wip": "r23a_parry_B", "label": "scale 0.44", "why": "scale 0.44, 12 sparks, cell 28x24"},
        "C": {"wip": "r23a_parry_C", "label": "scale 0.52", "why": "scale 0.52, 14 sparks, cell 32x28"},
    },
    "magicbig": {  # iteration 23: the magic big hit's jinking spark trails dithered into a dotted ring round the enemy (lead, live still)
        "K": {"approved": "hit_r23a_arcanum_big", "why": "now: zap-hit arcLen 18; the spark trails fade (dithered = dotted arcs), the smoke and the end dither"},
        "A": {"effect": "lightning/zap-hit", "extra": {"arcLen": 18, "sparks": "solid", "smoke": False}, "keep": 21, "minblob": 3, "why": "solid spark trails, no smoke, cut before the fern dithers away"},
        "B": {"effect": "lightning/zap-hit", "extra": {"arcLen": 18, "sparks": 0, "smoke": False}, "keep": 21, "minblob": 3, "why": "no sparks at all: the knot and its fern only"},
        "C": {"effect": "lightning/zap-hit", "extra": {"arcLen": 18, "sparks": "solid", "smoke": False}, "keep": 15, "minblob": 3, "why": "A ending at 15 frames (while the fern is bright)"},
    },
    "bowbig": {  # iteration 23: the bow's big hit without the dashed streaks / dotted half ring (critic, Run 23)
        "K": {"approved": "hit_r23a_sagitta_big", "why": "now: the puncture at floor height; its sparks skid along the floor into dashes, the half ring dithers"},
        "A": {"effect": "impacts/bullet-impact", "extra": {"height": 0, "seed": 31, "ring": False}, "keep": 7, "minblob": 3, "why": "the same puncture, no half ring, cut before the floor skid (7 frames)"},
        "B": {"effect": "impacts/bullet-impact", "extra": {"height": 14, "seed": 31, "ring": False, "skid": False}, "keep": 8, "minblob": 4, "pivot": "0,-14", "why": "the hit point 14 px up (pivot on it), no floor skid (sparks never bounce into a dashed row), no ring, 8 frames (ends while every streak is solid), specks dropped"},
        "C": {"effect": "impacts/bullet-impact", "extra": {"height": 14, "seed": 31, "ring": False, "skid": False}, "keep": 12, "minblob": 4, "pivot": "0,-14", "why": "B at 12 frames (the streaks shrink to 3-4 px at the end)"},
    },
    "block": {
        "A": {"approved": "hit_impact_steel", "why": "the steel hit-impact the game already owns (calamity/hit-impact, steel ramp): a small white flash, inked chips"},
        "B": {"effect": "impacts/hit-spark", "extra": {"height": 0, "seed": 7}, "why": "pixelfx's everyday hit spark in steel: a lopsided cross flare, one long ray, chips"},
        "C": {"effect": "calamity/hit-spark", "extra": {"height": 10, "spark": 0.7, "seed": 11}, "why": "the streak star in steel with a wide spark spray (sparks glancing off metal)"},
    },
}


def render(tag: str, letter: str, c: dict, pal: str) -> None:
    if "approved" in c or "wip" in c:
        return
    name = f"r23a_{tag}_{letter}_{pal}"
    out = WIP / name
    out.mkdir(parents=True, exist_ok=True)
    opts = {"palette": RAMPS[pal], **c["extra"]}
    snap = f"{pal},white"
    cmd = ["node", "tools/game-export.mjs", c["effect"], "--name", name, "--out", str(out), "--opts", json.dumps(opts), "--angles", "-90,-45,0,45,90",
           "--angle-opt", "aim", "--snap", snap, "--ramp", pal, "--max", "192", "--pad", "1", "--fps", "30", "--tail-min", "12"] + (["--pivot", c["pivot"]] if "pivot" in c else [])
    r = subprocess.run(cmd, cwd=PIXELFX, capture_output=True, text=True)
    print(letter, c["effect"], "rc", r.returncode, r.stderr.strip()[-300:])
    if r.returncode != 0:
        raise SystemExit("render failed: " + name)
    post(out / f"{name}.png", out / f"{name}.json", int(c.get("keep", 0)), int(c.get("minblob", 0)))
    meta = json.loads((out / f"{name}.json").read_text(encoding="utf-8"))
    outline(out / f"{name}.png", meta)


def post(png: Path, js: Path, keep: int, minblob: int) -> None:
    """Iteration 23 (the bow's big hit): keep only the first `keep` frames, and drop every 8-connected speck under `minblob` px in each cell
    (the specks are what reads as a dotted / dashed line). Before the ink outline."""
    if keep <= 0 and minblob <= 0:
        return
    import numpy as np
    from scipy import ndimage
    meta = json.loads(js.read_text(encoding="utf-8"))
    px = meta["meta"]["pixelfx"]
    n, rows = int(px["frames"]), len(px["angles"])
    cw, ch = px["frameSize"]
    m = min(n, keep) if keep > 0 else n
    a = np.array(Image.open(png).convert("RGBA"))
    out = np.zeros((rows * ch, m * cw, 4), np.uint8)
    frames = []
    for r in range(rows):
        for c in range(m):
            cell = a[r * ch:(r + 1) * ch, c * cw:(c + 1) * cw].copy()
            if minblob > 0:
                lab, k = ndimage.label(cell[..., 3] == 255, structure=np.ones((3, 3)))
                sizes = ndimage.sum(np.ones_like(lab), lab, range(1, k + 1))
                for i, sz in enumerate(sizes, 1):
                    if sz < minblob:
                        cell[lab == i] = 0
            out[r * ch:(r + 1) * ch, c * cw:(c + 1) * cw] = cell
            fr = dict(meta["frames"][r * n + c])
            fr["frame"] = {"x": c * cw, "y": r * ch, "w": cw, "h": ch}
            frames.append(fr)
    meta["frames"] = frames
    for r, t in enumerate(meta["meta"]["frameTags"]):
        t["from"], t["to"] = r * m, r * m + m - 1
    meta["meta"]["size"] = {"w": m * cw, "h": rows * ch}
    px["frames"] = m
    px["columns"] = m
    Image.fromarray(out).save(png)
    js.write_text(json.dumps(meta, indent=1), encoding="utf-8")


def paths(tag: str, letter: str, c: dict, pal: str) -> tuple[Path, Path, str]:
    if "approved" in c:
        d = APPROVED / c["approved"]
        return d / f"{c['approved']}.png", d / f"{c['approved']}.json", c["approved"]
    if "wip" in c:
        d = WIP / c["wip"]
        return d / f"{c['wip']}.png", d / f"{c['wip']}.json", c["wip"] + " " + c.get("label", "")
    name = f"r23a_{tag}_{letter}_{pal}"
    return WIP / name / f"{name}.png", WIP / name / f"{name}.json", c["effect"]


def hero_tile() -> Image.Image:
    rows = json.load(open(AUDIT, encoding="utf-8"))["rows"]
    k = next(i for i, r in enumerate(rows) if r["anim"] == "sword_hit1" and r["fr"] == 2)
    return Image.fromarray(e_strip.tile(rows[k]))


def sheet(tag: str, pal: str, cands: dict) -> Path:
    OUT.mkdir(parents=True, exist_ok=True)
    t0 = hero_tile().convert("RGBA")
    X0, Y0 = e_strip.X0, e_strip.Y0
    base = Image.new("RGBA", (t0.width + 48, t0.height), (27, 31, 51, 255))
    base.paste(t0, (0, 0))
    S, nf = 2, 10
    step = 2 if tag in ("bowbig", "magicbig") else 1  # the tail: every other frame up to f24
    nf = 13 if tag in ("bowbig", "magicbig") else nf
    cw, ch = base.size
    img = Image.new("RGB", (nf * (cw * S + 2) + 4, len(cands) * (ch * S + 16) + 4), (12, 12, 16))
    dr = ImageDraw.Draw(img)
    for ri, (letter, c) in enumerate(cands.items()):
        png, js, eff = paths(tag, letter, c, pal)
        if not png.exists():
            continue
        fr, pv = frames_of(png, js, "a000")
        for k in range(nf):
            fi = k * step
            if fi >= len(fr):
                continue
            cell = base.copy()
            at = (-X0 + 30, -Y0 - 26)  # the contact point: 30 px in front of his feet, 26 up
            cell.alpha_composite(fr[fi], (at[0] - pv[0], at[1] - pv[1]))
            big = cell.convert("RGB").resize((cw * S, ch * S), Image.NEAREST)
            x = 4 + k * (cw * S + 2)
            y = 4 + ri * (ch * S + 16)
            img.paste(big, (x, y + 14))
            dr.text((x + 2, y), f"{letter} f{fi}/{len(fr)} {eff}", fill=(230, 230, 230))
    p = OUT / f"{tag}_{pal}.png"
    img.save(p)
    (OUT / f"candidates_{tag}.json").write_text(json.dumps({k: {kk: vv for kk, vv in v.items() if kk != 'extra'} for k, v in cands.items()}, indent=1), encoding="utf-8")
    print("sheet", p.relative_to(ROOT), img.size)
    return p


def main() -> int:
    tag = sys.argv[sys.argv.index("--set") + 1] if "--set" in sys.argv else "block"
    pal = sys.argv[sys.argv.index("--weapon") + 1] if "--weapon" in sys.argv else "steel"
    cands = SETS[tag] if tag in SETS else SETS_BIG(pal)
    tag = tag if tag in SETS else "big"
    if "--render" in sys.argv:
        for letter, c in cands.items():
            render(tag, letter, c, pal)
    sheet(tag, pal, cands)
    return 0


def SETS_BIG(pal: str) -> dict:
    """Item 4: the big hit per weapon, each weapon its own SHAPE (Run 22 had one starburst recoloured three ways). No rings, no crosshair."""
    return {
        "ferrum": {
            "A": {"effect": "calamity/big-hit", "extra": {"shape": "fan", "height": 12, "spark": 0.3}, "why": "a forward fan of long rays: a cut going through"},
            "B": {"effect": "impacts/blunt-hit", "extra": {"height": 0}, "why": "a heavy thud: a white-hot blob, inked wedges, clods"},
            "C": {"effect": "calamity/big-hit", "extra": {"shape": "spokes", "height": 12, "spark": 0.3}, "why": "ten even rays all round with sparks and shards"},
        },
        "arcanum": {
            "A": {"effect": "explosions/implosion", "extra": {}, "why": "streaks rush in, a dark point collapses, then a sharp pop"},
            "B": {"effect": "arcane/mana-burst", "extra": {}, "why": "energy rushes in and blows out, flinging runes that pop into sparks"},
            "C": {"effect": "lightning/zap-hit", "extra": {}, "why": "the hit point overloads into a knot of crackling zigzags"},
            "D": {"effect": "lightning/zap-hit", "extra": {"arcLen": 18}, "why": "C with the incoming arc cut to an 18 px stub (it trailed ~66 px back toward him)"},
        },
        "sagitta": {
            "A": {"effect": "ice/ice-shatter", "extra": {}, "why": "the target cracks and bursts into tumbling shards (the arrow's point shatters it)"},
            "B": {"effect": "lightning/zap-hit", "extra": {}, "why": "a knot of crackling zigzags at the point"},
            "C": {"effect": "impacts/bullet-impact", "extra": {"height": 0, "seed": 31}, "why": "a puncture: a hot half-star, a back-spray cone (the third bow look, bigger seed)"},
        },
    }[pal] | {"K": {"approved": f"hit_r22a_{pal}_big", "why": "now (Run 22): the ring-less starburst, the same shape for every weapon"}}


if __name__ == "__main__":
    raise SystemExit(main())
