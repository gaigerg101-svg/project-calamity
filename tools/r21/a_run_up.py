#!/usr/bin/env python3
"""Run 21 lane A (P2, the bow audit): the UP band on the run. Before, aiming straight up while running showed the standing crouch drawing
sliding along the floor (the up-forward, forward and down-forward bands have run-aim legs since Run 12-13). Same chain as Run 13's
bow_run_aim_upfwd (tools/pixellab/r13_clips.py): a PixMiniMax take from the bow_draw_up full drawing (first = last frame, 16 frames, "upper
body and aim held steady straight up, legs run a full cycle", docs/pixellab_log_r21.md), warm_boost, r12_clips.build (palette snap, stride,
pivot), the costume's boots; the bow keys from bow_draw_up's full draw, its hand on the TOP fist of each drawing (the r13 finder masks the top
rows: the up band's bow fist is there).

    python -I tools/r21/a_run_up.py      then: python tools/r21/a_bow_sockets.py bow_run_aim_up, and an import
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "pixellab"))
import r12_clips as rc  # noqa: E402
import r13_clips as r13  # noqa: E402

CLIP = "bow_run_aim_up"
SPEC = {"loop": True, "align": "clip", "stride": True, "canvas": [80, 80], "baseline": 75, "pivot_x": 36, "bow": "draw", "boots": True,
        "drawings": [{"name": f"aim_{i}", "src": f"takes/r21_aimup_bow_a/warm/f{i:02d}.png", "hold": 1} for i in range(0, 16)]}
SKIN = ((0xB0, 0x8D, 0x57), (0x9C, 0x6A, 0x42), (0xD9, 0xCB, 0xB0))


def top_fist(c: np.ndarray) -> tuple[float, float, np.ndarray] | None:
    m = np.zeros(c.shape[:2], bool)
    for col in SKIN:
        m |= (c[..., :3] == np.array(col, np.uint8)).all(axis=2) & (c[..., 3] == 255)
    lbl, n = ndimage.label(m, structure=np.ones((3, 3)))
    best = None
    for k in range(1, n + 1):
        ys, xs = np.nonzero(lbl == k)
        if len(xs) >= 3 and (best is None or ys.min() < best[3]):
            best = (float(xs.mean()), float(ys.mean()), lbl == k, int(ys.min()))
    return None if best is None else best[:3]


def main() -> int:
    rc.SPECS[CLIP] = SPEC
    rc.build(CLIP)
    r13.boots(CLIP, SPEC)
    src = json.loads((rc.CLIPS / "bow_draw_up.json").read_text(encoding="utf-8"))
    full = [k for k in src["bow"] if k.get("name") == "full"][0]
    jp = rc.CLIPS / f"{CLIP}.json"
    info = json.loads(jp.read_text(encoding="utf-8"))
    w, h = int(info["cell"][0]), int(info["cell"][1])
    strip = np.array(Image.open(rc.STRIPS / f"{CLIP}.png").convert("RGBA"))
    n = strip.shape[1] // w
    fist = np.zeros((h, w * n, 4), np.uint8)
    keys = []
    for i in range(n):
        cell = strip[:, i * w:(i + 1) * w]
        k = {"frame": i, "name": f"aim_{i}"}
        for f in ("lock", "state", "draw", "angle_k", "arrow", "nock_gap"):
            k[f] = full.get(f)
        tf = top_fist(cell)
        if tf is not None:
            k["x"], k["y"] = int(round(tf[0])), int(round(tf[1]))
            fist[:, i * w:(i + 1) * w][tf[2]] = cell[tf[2]]
        keys.append(k)
    info["bow"] = keys
    info["about"] = info.get("about", "") + " | Run 21 A: tools/r21/a_run_up.py (the up band on the run)"
    jp.write_text(json.dumps(info, indent=1), encoding="utf-8")
    Image.fromarray(fist, "RGBA").save(rc.STRIPS / "bow" / f"fist_{CLIP}.png")
    print(CLIP, n, "drawings", [(k.get("x"), k.get("y")) for k in keys], "stride" in info, info.get("run_phase0"))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
