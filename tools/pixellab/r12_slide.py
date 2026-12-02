#!/usr/bin/env python3
"""r12_slide: boot slide of the distance-driven Run 12 clips, offline (Run 12 lane B).

    python -I tools/pixellab/r12_slide.py

Replays hero_pl_visual._stride_at at the clip's ground speed: per tick the drawing k and the foot lock shift, then the planted boot (the run of opaque pixels on the
lowest row) in world px. A boot that stays down moves by the slide; a jump over 8 px is a new step (not counted). Prints mean / worst px per tick and steps per cycle.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
CLIPS = {"sprint": (5.0, 1), "bow_run_aim_fwd": (4.0, 1), "bow_run_aim_back": (4.0, -1), "magic_run_aim_fwd": (4.0, 1), "magic_run_aim_back": (4.0, -1)}


def boots(c: np.ndarray) -> list[float]:
    """The centre x of each run of opaque pixels on the lowest row (runs split by gaps of 3 columns or more)."""
    ys, xs = np.nonzero(c[..., 3] == 255)
    row = np.sort(xs[ys == ys.max()])
    runs: list[list[int]] = [[int(row[0])]]
    for x in row[1:]:
        if x - runs[-1][-1] >= 3:
            runs.append([int(x)])
        else:
            runs[-1].append(int(x))
    return [float(np.mean(r)) for r in runs]


def main() -> int:
    for clip, (speed, sgn) in CLIPS.items():
        info = json.loads((ROOT / "data/anim/hero_pl" / f"{clip}.json").read_text(encoding="utf-8"))
        strip = np.array(Image.open(ROOT / "assets/approved/hero_pl" / f"{clip}.png").convert("RGBA"))
        cw = int(info["cell"][0])
        cells = [strip[:, i * cw:(i + 1) * cw] for i in range(len(info["holds"]))]
        st = [float(v) for v in info["stride"]]
        cycle = sum(st)
        prev = None
        slides: list[float] = []
        steps = 0
        d = 0.0
        hx = 0.0
        ticks = int(cycle / speed * 4)
        for _ in range(ticks):
            d += speed
            hx += speed * sgn
            m = d % cycle
            acc = 0.0
            k = len(st) - 1
            for i, s in enumerate(st):
                if m < acc + s:
                    k = i
                    break
                acc += s
            foot = -round(m - acc - cycle / len(st) * 0.5) * sgn  # measured from the drawing's start, as hero_pl_visual does
            if clip != "sprint":  # the sprint is two layers (the legs take all of it); a full-body drawing is clamped (R12_FOOT_LOCK_MAX)
                foot = max(-2.0, min(2.0, foot))
            world = [hx + b + foot for b in boots(cells[k])]
            if prev is not None:
                best = min(abs(w - p) for w in world for p in prev)
                if best > 8.0:
                    steps += 1
                else:
                    slides.append(best)
            prev = world
        print(f"{clip}: cycle {cycle:.1f} px = {cycle / speed:.1f} ticks, slide mean {np.mean(slides):.2f} worst {max(slides):.1f} px/tick, re-plants {steps}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
