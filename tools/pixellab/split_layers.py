#!/usr/bin/env python3
"""split_layers: cut the hero's PixelLab clips into two body layers (Run 06, lane A, rule 16).

    python -I tools/pixellab/split_layers.py            # every clip below
    python -I tools/pixellab/split_layers.py --montage out.png   # also write a debug sheet (upper cuts on the run legs)

Legs layer  = a locomotion clip (idle, run, jump_rise, jump_fall, jump_land) with everything above its belt row cleared.
Upper layer = an action clip (sword hit 1-3, air, up) with everything below its belt row + 2 cleared (a 2 px overlap onto the legs).
Both are whole drawings in the same cell as the clip they come from, so the engine places them with the same offsets.

The belt row of a drawing is found, not drawn by hand: the head top (the highest row with a run of 6 or more body pixels, blade and
steel ignored) plus BELT_FROM_HEAD (the torso is 26 px from head top to belt; a crouch shortens the legs, not the torso). The hip point (belt
row, mean x of the body pixels just above it) is what the engine uses to put an upper drawing on a legs drawing so they never separate.

Writes assets/approved/hero_pl/layers/<clip>_legs.png | <clip>_up.png and data/anim/hero_pl/layers.json. Nothing here runs in the game.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent.parent
STRIPS = ROOT / "assets" / "approved" / "hero_pl"
CLIPS = ROOT / "data" / "anim" / "hero_pl"
OUT = STRIPS / "layers"
BELT_FROM_HEAD = 26
OVERLAP = 2
LEGS_CLIPS = ["idle", "run", "jump_rise", "jump_fall", "jump_land", "apex", "run_start", "sprint"]
UP_CLIPS = ["run", "sprint", "sword_hit1", "sword_hit2", "sword_hit3", "sword_air", "sword_up", "run_start", "sword_hit1_upfwd", "sword_hit2_upfwd", "sword_air_upfwd", "sword_air_downfwd"]


def steel_mask(img: np.ndarray) -> np.ndarray:
    """Blade-like pixels: bright and nearly grey (the coat is dark navy, the skin warm)."""
    rgb = img[..., :3].astype(int)
    mx, mn = rgb.max(axis=2), rgb.min(axis=2)
    sat = (mx - mn) / np.maximum(mx, 1)
    return (mx >= 150) & (sat < 0.2)


def head_top(img: np.ndarray, x_lo: int, x_hi: int) -> int:
    """First row from the top where the body (not the blade, not a cross-guard) is at least 5 px wide for 3 rows in a row: the head."""
    a = img[..., 3] > 127
    body = a & ~steel_mask(img)
    best_runs = []
    for y in range(img.shape[0]):
        best = run = 0
        for v in body[y, x_lo:x_hi]:
            run = run + 1 if v else 0
            best = max(best, run)
        best_runs.append(best)
    for y in range(len(best_runs) - 2):
        if best_runs[y] >= 5 and best_runs[y + 1] >= 5 and best_runs[y + 2] >= 5:
            return y
    return -1


def analyse(img: np.ndarray, feet_x: float) -> dict:
    h, w = img.shape[:2]
    x_lo, x_hi = max(0, int(feet_x) - 24), min(w, int(feet_x) + 28)
    top = head_top(img, x_lo, x_hi)
    if top < 0:
        ys = np.where(img[..., 3] > 127)[0]
        top = int(ys.min()) if len(ys) else 0
    belt = top + BELT_FROM_HEAD
    a = (img[..., 3] > 127) & ~steel_mask(img)
    rows = a[max(0, belt - 4): belt + 1, :]
    xs = np.where(rows)[1]
    hip_x = float(xs.mean()) if len(xs) else float(feet_x)
    return {"head_top": int(top), "belt_y": int(belt), "hip_x": round(hip_x, 1)}


def cut(img: np.ndarray, belt: int, keep: str) -> np.ndarray:
    out = img.copy()
    if keep == "legs":
        out[:belt, :, :] = 0
    else:
        out[belt + OVERLAP:, :, :] = 0
    return out


def main() -> int:
    OUT.mkdir(parents=True, exist_ok=True)
    layers: dict = {}
    sheets: dict[str, np.ndarray] = {}
    for clip, keep in [(c, "legs") for c in LEGS_CLIPS] + [(c, "up") for c in UP_CLIPS]:
        info = json.loads((CLIPS / f"{clip}.json").read_text(encoding="utf-8"))
        cw, ch = info["cell"]
        strip = np.array(Image.open(STRIPS / f"{clip}.png").convert("RGBA"))
        n = strip.shape[1] // cw
        feet = info.get("feet_x", [cw / 2] * n)
        out = np.zeros_like(strip)
        rows = []
        for i in range(n):
            cell = strip[:, i * cw:(i + 1) * cw]
            a = analyse(cell, feet[i])
            out[:, i * cw:(i + 1) * cw] = cut(cell, a["belt_y"], keep)
            rows.append(a)
        Image.fromarray(out).save(OUT / f"{clip}_{'legs' if keep == 'legs' else 'up'}.png")
        layers[f"{clip}_{keep}"] = {"clip": clip, "layer": keep, "cell": info["cell"], "anchor": info["anchor"], "drawings": rows}
        sheets[f"{clip}_{keep}"] = out
    (CLIPS / "layers.json").write_text(json.dumps({"belt_from_head": BELT_FROM_HEAD, "overlap": OVERLAP, "clips": layers}, indent=1), encoding="utf-8")
    print("wrote", len(layers), "clips to", OUT)
    for clip, d in layers.items():
        print(f"{clip:16s} belt_y {[r['belt_y'] for r in d['drawings']]} head_top {[r['head_top'] for r in d['drawings']]} hip_x {[r['hip_x'] for r in d['drawings']]}")
    if "--montage" in sys.argv:
        mp = Path(sys.argv[sys.argv.index("--montage") + 1])
        montage(layers, mp)
    return 0


def montage(layers: dict, path: Path) -> None:
    """Upper cuts of hit 1 / hit 2 / hit 3 on the run legs (drawing 0..7), aligned by the hip point."""
    run = json.loads((CLIPS / "run.json").read_text(encoding="utf-8"))
    rl = layers["run_legs"]
    legs_strip = np.array(Image.open(OUT / "run_legs.png"))
    cells = []
    for clip in ("sword_hit1", "sword_hit2", "sword_hit3", "sword_air"):
        info = json.loads((CLIPS / f"{clip}.json").read_text(encoding="utf-8"))
        up_strip = np.array(Image.open(OUT / f"{clip}_up.png"))
        ucw, uch = info["cell"]
        ua = info["anchor"]
        for i, ud in enumerate(layers[clip + "_up"]["drawings"]):
            li = (i * 3) % 8
            ld = rl["drawings"][li]
            canvas = Image.new("RGBA", (240, 150), (40, 40, 60, 255))
            # legs cell 64x64 anchor (32,59) -> world feet at (80, 90)
            lcell = Image.fromarray(legs_strip[:, li * 64:(li + 1) * 64])
            canvas.alpha_composite(lcell, (110 - 32, 130 - 59))
            # upper: hip of the legs drawing in world
            hipw = (110 - 32 + ld["hip_x"], 130 - 59 + ld["belt_y"])
            ucell = Image.fromarray(up_strip[:, i * ucw:(i + 1) * ucw])
            ox = int(round(hipw[0] - ud["hip_x"]))
            oy = int(round(hipw[1] - ud["belt_y"]))
            canvas.alpha_composite(ucell, (ox, oy)) if ox >= 0 and oy >= 0 else None
            cells.append(canvas.resize((360, 225), Image.NEAREST))
    cols = 5
    rows = (len(cells) + cols - 1) // cols
    sheet = Image.new("RGBA", (cols * 360, rows * 225), (0, 0, 0, 255))
    for k, c in enumerate(cells):
        sheet.alpha_composite(c, ((k % cols) * 360, (k // cols) * 225))
    sheet.save(path)


if __name__ == "__main__":
    sys.exit(main())
