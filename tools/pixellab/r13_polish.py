#!/usr/bin/env python3
"""r13_polish: Run 13 lane B polish on approved drawings, no new generations. Always rebuilt from the Run 12 commit, so it can be re-run.

    python -I tools/pixellab/r13_polish.py dash | wings      (dash: then python tools/paperdoll/sockets_masks.py; both: then an import)

dash   dash_slash: a drawn speed smear trailing the body on the contact drawing, a short remnant on the follow. Hard alpha, cloth colours only (no gold: gold means parry; the sword stays unglowing).
       The cell widens to 96 px (32 px more behind him) so the smear has room; the same 4 drawings and holds, so lane C's drawing_map is untouched.
wings  seraph_wings_pale: bone ramp -> dusk violet, all under the hero's trim and skin in brightness, so he is the clearest thing on screen.
"""
from __future__ import annotations

import io
import json
import subprocess
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
REV = "4aa7d4b0"
STRIPS = ROOT / "assets" / "approved" / "hero_pl"
CLIPS = ROOT / "data" / "anim" / "hero_pl"
PAD = 32
LEAD, CLOTH, DUSK = (0x76, 0x6C, 0x98), (0x4A, 0x4E, 0x5C), (0x2E, 0x27, 0x42)
PATTERN = (22, 14, 27, 9, 18, 4, 24, 12, 16, 7)  ## streak length per pair of rows: ragged, so it reads as speed and not as a block
WING_MAP = {"#c8b890": "#50467f", "#b8a58a": "#4a4166", "#b8957e": "#443060", "#766c98": "#2e2742", "#3b221f": "#23202b"}


def show(path: str) -> bytes:
    return subprocess.run(["git", "show", f"{REV}:{path}"], cwd=ROOT, capture_output=True, check=True).stdout


def rgb(h: str) -> tuple[int, int, int]:
    return tuple(int(h[i:i + 2], 16) for i in (1, 3, 5))


def smear(c: np.ndarray, scale: float, lead: bool) -> None:
    """Streaks behind the body on `c` (facing right), row by row from the rearmost solid pixel, thinning to every other pixel at the tail."""
    ys = np.nonzero(c[..., 3] == 255)[0]
    top, bot = int(ys.min()), int(ys.max())
    for y in range(top + 8, bot - 2):
        xs = np.nonzero(c[y, :, 3] == 255)[0]
        if xs.size == 0:
            continue
        n = int(PATTERN[((y - top) // 2) % len(PATTERN)] * scale)
        rear = int(xs.min())
        for k in range(1, n + 1):
            x = rear - k
            if x < 0:
                break
            tail = k > n * 0.6
            if tail and k % 2 == 0:
                continue
            col = DUSK if tail else CLOTH
            if lead and (y - top) % 10 == 4 and not tail:
                col = LEAD
            c[y, x, :3] = col
            c[y, x, 3] = 255


def lean_forward(c: np.ndarray, waist: int, n: int) -> None:
    """Rows above the waist move n px forward, the last 6 rows by half, so the chest leads the hips with no step at the belt."""
    for y in range(waist):
        k = n if y < waist - 6 else (n + 1) // 2
        row = c[y].copy()
        c[y] = 0
        c[y, k:] = row[:c.shape[1] - k]


def dash() -> None:
    clip = "dash_slash"
    info = json.loads(show(f"data/anim/hero_pl/{clip}.json"))
    strip = np.array(Image.open(io.BytesIO(show(f"assets/approved/hero_pl/{clip}.png"))).convert("RGBA"))
    w, h = int(info["cell"][0]), int(info["cell"][1])
    cells = []
    for i in range(strip.shape[1] // w):
        c = np.zeros((h, w + PAD, 4), np.uint8)
        c[:, PAD:] = strip[:, i * w:(i + 1) * w]
        cells.append(c)
    waist = int(info["anchor"][1]) - 26
    pushes = {1: 3, 2: 1}  # the line of action, pushed past natural on the contact, settling on the follow: chest forward of the hips
    for i, n in pushes.items():
        lean_forward(cells[i], waist, n)
    smear(cells[1], 1.0, True)
    smear(cells[2], 0.3, False)
    Image.fromarray(np.concatenate(cells, axis=1), "RGBA").save(STRIPS / f"{clip}.png")
    info["cell"] = [w + PAD, h]
    info["anchor"] = [int(info["anchor"][0]) + PAD, int(info["anchor"][1])]
    for k in ("feet_x", "front_foot_x"):
        info[k] = [float(v) + PAD for v in info[k]]
    for s in info["sword"]:
        s["x"] = int(s["x"]) + PAD + pushes.get(int(s["frame"]), 0)
    info["about"] = "Run 13 lane B: tools/pixellab/r13_polish.py (speed smear on the contact drawing, 96 px cell)"
    (CLIPS / f"{clip}.json").write_text(json.dumps(info, indent=1), encoding="utf-8")
    print(clip, "smear done, cell", info["cell"])


def wings() -> None:
    rel = "assets/approved/hero_pl/gear/seraph_wings_pale.png"
    a = np.array(Image.open(io.BytesIO(show(rel))).convert("RGBA"))
    out = a.copy()
    for src, dst in WING_MAP.items():
        m = (a[..., :3] == np.array(rgb(src), np.uint8)).all(axis=2) & (a[..., 3] == 255)
        out[m, :3] = rgb(dst)
    Image.fromarray(out, "RGBA").save(ROOT / rel)
    solid = out[out[..., 3] == 255][:, :3].astype(float)
    lum = solid @ np.array([0.2126, 0.7152, 0.0722])
    print("wings: brightest", round(float(lum.max())), "mean", round(float(lum.mean())))


if __name__ == "__main__":
    {"dash": dash, "wings": wings}[sys.argv[1]]()
