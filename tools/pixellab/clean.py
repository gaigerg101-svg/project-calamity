#!/usr/bin/env python3
"""clean: make PixelLab frames game-ready (Run 05, the order from calamity-pixellab-pipeline.md).

    python -I tools/pixellab/clean.py <in dir or pngs...> --out <dir> [--canvas 128x96] [--baseline 91] [--pivot-x 48]
                                      [--kind attack|run|idle|air] [--no-largest]

PixelLab-side steps (`correct_pixelart` strength 0.1, `reduce_colors`) are MCP calls made by hand and logged in
docs/pixellab_log.md; they are optional here because the snap below is the step that matters. Local steps, in order:
  0. colour match: one OKLab mean/spread transfer for the whole clip onto the idle key (undoes PixelLab colour drift: the long-sword state came back lighter and redder than the key);
  1. hard alpha 0/255 (cut at 128);
  2. snap every opaque pixel onto the hero subset of the 48 master colours of art/palette.json BY KIND (pl_common.snap_hero:
     light / warm / cloth ramp by lightness) so the jacket stays cloth; --full-master snaps plain nearest onto all 48;
  3. strip baked smear and floating specks: keep the largest blob (8-connected, 1 px bridge);
  4. place on the canvas: one fixed x shift for the whole clip (so the torso does not jitter), and for ground kinds a per-frame
     y shift so the lowest opaque row is on the baseline (feet on one line). A frame that needs more than 3 px of y shift is
     reported (the take probably floats or sinks) but still written, the form check then decides.
Writes f00.png... and clean.json (the numbers). Nothing here runs in the game.
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import pl_common as pc  # noqa: E402


def place(f: np.ndarray, cw: int, ch: int, dx: int, dy: int) -> np.ndarray:
    out = np.zeros((ch, cw, 4), dtype=np.uint8)
    h, w = f.shape[:2]
    for y in range(h):
        ty = y + dy
        if not 0 <= ty < ch:
            continue
        for_x0, for_x1 = max(0, -dx), min(w, cw - dx)
        if for_x1 > for_x0:
            out[ty, for_x0 + dx:for_x1 + dx] = f[y, for_x0:for_x1]
    return out


def clean_clip(frames: list[np.ndarray], canvas: tuple[int, int], baseline: int, pivot_x: int, kind: str,
               largest: bool = True, full_master: bool = False, match: bool = True) -> tuple[list[np.ndarray], dict]:
    master = pc.load_master()
    cw, ch = canvas
    snapped, removed = [], []
    ref_p = pc.IDLE_KEY
    if match and ref_p.exists():
        frames = pc.colour_match(frames, pc.load_frames([ref_p]))
    for f in frames:
        s = pc.snap_frame(f, master) if full_master else pc.snap_hero(f)
        n = 0
        if largest:
            s, n = pc.keep_largest_blob(s)
        snapped.append(s)
        removed.append(n)
    # one x shift for the whole clip: put the first frame's lowest-row centre on pivot_x
    bb0 = pc.bbox(snapped[0])
    assert bb0 is not None, "first frame is empty"
    ys, xs = np.where(snapped[0][..., 3] == 255)
    foot_rows = ys >= bb0[3] - 3
    foot_cx = int(round(xs[foot_rows].mean()))
    dx = pivot_x - foot_cx
    out, ys_shift = [], []
    for s in snapped:
        bb = pc.bbox(s)
        dy = (baseline - bb[3]) if (kind in ("idle", "run", "attack") and bb is not None) else 0
        ys_shift.append(dy)
        out.append(place(s, cw, ch, dx, dy))
    info = {"canvas": [cw, ch], "baseline": baseline, "pivot_x": pivot_x, "x_shift": dx, "y_shifts": ys_shift,
            "specks_removed": removed, "needs_big_y_shift": [i for i, d in enumerate(ys_shift) if abs(d) > 3]}
    return out, info


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("paths", nargs="+")
    ap.add_argument("--out", required=True)
    ap.add_argument("--canvas", default="128x96")
    ap.add_argument("--baseline", type=int, default=pc.BASELINE_Y)
    ap.add_argument("--pivot-x", type=int, default=pc.PIVOT_X)
    ap.add_argument("--kind", default="attack", choices=("idle", "run", "attack", "air"))
    ap.add_argument("--no-largest", action="store_true")
    ap.add_argument("--no-match", action="store_true", help="skip the OKLab colour match to the idle key")
    ap.add_argument("--full-master", action="store_true", help="snap to all 48 master colours instead of the hero subset")
    a = ap.parse_args()
    paths: list[Path] = []
    for p in a.paths:
        pp = Path(p)
        paths += sorted(pp.glob("*.png")) if pp.is_dir() else [pp]
    cw, ch = (int(v) for v in a.canvas.split("x"))
    frames = pc.load_frames(paths)
    out, info = clean_clip(frames, (cw, ch), a.baseline, a.pivot_x, a.kind, not a.no_largest, a.full_master, not a.no_match)
    pc.save_frames(out, Path(a.out))
    (Path(a.out) / "clean.json").write_text(json.dumps(info, indent=1), encoding="utf-8")
    print(json.dumps(info))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
