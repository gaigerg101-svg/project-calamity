#!/usr/bin/env python3
"""legs_composite (Run 11 A7, lead b2 note: "loop the run legs under the cast"): rebuilds a running special's drawings OFFLINE as one
full-body drawing per drawing: the special's own upper body above the waist row and the run cycle's legs below it, the run drawing
picked by the tick the drawing starts on (the run's own holds, so the legs keep the run's pace). The run legs are shifted so their waist
lines up with the special's waist. Pixels of the special below the waist that sit in FRONT of the body (the casting hand) are kept on top.
Nothing is layered at runtime: the game still shows one drawing per tick.

    python -I tools/pixellab/pops/legs_composite.py magic_pillar_run 38 3 [--front=7]
      clip, waist row (cell y), first run drawing; writes assets/approved/hero_pl/<clip>.png in place (the json is untouched)
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[3]
STRIPS = ROOT / "assets" / "approved" / "hero_pl"
CLIPS = ROOT / "data" / "anim" / "hero_pl"


def cells(strip: np.ndarray, w: int) -> list[np.ndarray]:
    return [strip[:, i * w:(i + 1) * w].copy() for i in range(strip.shape[1] // w)]


def waist_x(c: np.ndarray, y0: int, y1: int) -> float:
    m = c[y0:y1, :, 3] > 127
    xs = np.where(m.any(axis=0))[0]
    return float(xs.mean()) if len(xs) else 32.0


def main() -> int:
    clip, split, run0 = sys.argv[1], int(sys.argv[2]), int(sys.argv[3])
    front = 7
    nodx = "--nodx" in sys.argv  # the run legs stay where the run draws them (the run's own pace; the waist may step 1-3 px)
    for a in sys.argv[4:]:
        if a.startswith("--front="):
            front = int(a[8:])
    info = json.loads((CLIPS / f"{clip}.json").read_text(encoding="utf-8"))
    w = int(info["cell"][0])
    sp = cells(np.array(Image.open(STRIPS / f"{clip}.png").convert("RGBA")), w)
    run_info = json.loads((CLIPS / "run.json").read_text(encoding="utf-8"))
    rn = cells(np.array(Image.open(STRIPS / "run.png").convert("RGBA")), w)
    rh = [int(h) for h in run_info["holds"]]
    cyc = sum(rh)
    off = sum(rh[:run0])  # the run cycle's tick where drawing run0 starts
    def run_at(t: int) -> int:
        k = (off + t) % cyc
        acc = 0
        for i, h in enumerate(rh):
            acc += h
            if k < acc:
                return i
        return 0
    out = []
    t = 0
    picks = []
    for i, c in enumerate(sp):
        r = rn[run_at(t)]
        picks.append(run_at(t))
        dx = 0 if nodx else int(round(waist_x(c, split - 4, split) - waist_x(r, split - 4, split)))
        rs = np.zeros_like(r)
        if dx >= 0:
            rs[:, dx:] = r[:, :w - dx]
        else:
            rs[:, :w + dx] = r[:, -dx:]
        o = c.copy()
        o[split:] = rs[split:]
        wx = waist_x(c, split - 4, split)
        below = c[split:]
        keep = (below[..., 3] > 127)
        xs = np.arange(w)[None, :].repeat(below.shape[0], axis=0)
        keep &= xs > wx + front  # the casting hand / arm in front of the body
        o[split:][keep] = below[keep]
        out.append(o)
        t += int(info["holds"][i])
    strip = np.concatenate(out, axis=1)
    Image.fromarray(strip).save(STRIPS / f"{clip}.png")
    print(f"{clip}: {len(out)} drawings, legs from run drawings {picks}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
