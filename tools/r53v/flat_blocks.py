#!/usr/bin/env python3
"""Run 53 lane V: the flattest opaque blocks of a Snow room's PLAY pictures (the lead: "flat dark void blocks", "flat slabs"), where an Ichor vein (a lit
crack in the rock face) breaks the mass with a value step. python tools/r53v/flat_blocks.py <room> [--block=64] [--std=7] [--below=40]
Prints per chunk the flattest fully opaque block (world centre, its luma std and mean) that lies >= --below px under the walk ground at its x."""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from flat_spots import y_at  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
room = sys.argv[1]
a = dict(s.split("=", 1) for s in sys.argv[2:] if "=" in s)
B, STD, BELOW = int(a.get("--block", 64)), float(a.get("--std", 7)), float(a.get("--below", 40))
d = json.loads((ROOT / f"data/snow/{room}_r38.json").read_text(encoding="utf-8"))
top = float(d.get("top", -360))
for c in d["chunks"]:
    p = ROOT / f"art/arenas/snow/{room}/play/{c['id']}.png"
    if not p.exists():
        continue
    im = np.asarray(Image.open(p).convert("RGBA")).astype(np.float32)
    L = im[..., :3] @ np.array([0.299, 0.587, 0.114], dtype=np.float32)
    best = None
    for by in range(0, im.shape[0] - B + 1, B // 2):
        for bx in range(0, im.shape[1] - B + 1, B // 2):
            if (im[by:by + B, bx:bx + B, 3] < 128).any():
                continue
            sd = float(L[by:by + B, bx:bx + B].std())
            wx, wy = c["x0"] + bx + B / 2, top + by + B / 2
            gys = [g for g in (y_at(pl, wx) for pl in d["ground"]) if g is not None and g <= wy - BELOW]
            if not gys or sd > STD:
                continue
            if best is None or sd < best[0]:
                best = (sd, int(wx), int(wy), float(L[by:by + B, bx:bx + B].mean()), int(max(gys)))
    if best:
        print(f"{c['id']:16s} x={best[1]} y={best[2]} std={best[0]:.1f} mean={best[3]:.0f} ground_above={best[4]}")
