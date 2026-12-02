"""Run 50 R: the foot-slide meter. A gait clip played while the body moves over the floor at a given ground speed: how far a PLANTED paw slides.

  python tools/r50r/slide.py walk --speed 6.5                 Run 49's walk as run_to plays it today (frame by tick, 6.5 px/tick)
  python tools/r50r/slide.py walk --speed 1.4                 the walk at its own stalk speed
  python tools/r50r/slide.py --r50 gallop --speed 6.5 --by distance   a Run 50 gait driven by distance (lane T's gait: phase = distance / stride_px)
  options: --ticks 48 (how long), --by tick|distance, --detail (every tick: drawing and each planted paw's world x)

From the spec's own part poses (the bake's transforms, tools/r50r/spacing.py poses_of): each paw part's every pixel per drawing, feet-line lift included. A paw is PLANTED in a drawing when that point is within 2 px of
its own floor row (its lowest point over the cycle: the far paws stand higher in the drawing). World x of a paw at tick t = body x (speed * t) + its column in the drawing on screen. Reported:
  slide   the largest move ON THE FLOOR of the same paw pixel (the lowest one when the paw lands; re-anchored when the paw rolls and that pixel lifts
          > 2 px) between two ticks in which the paw is planted (px per tick; the bar is <= 2 at 6.5);
  drift   the largest distance a paw travels from where it landed during one stance (px).
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import spacing  # noqa: E402

FEET = {"stand": ["nh_paw", "nf_paw", "fh_paw", "ff_paw"], "leap": ["nf_up", "nh_lo", "fh_lo"],
        "leap50": ["nf_lo", "ff_lo", "nh_lo", "fh_lo"]}
PLANT_PX = 2.0


def contacts(name: str, r50: bool) -> tuple[dict, list[dict[str, tuple[float, float]]], list[dict[str, np.ndarray]]]:
    """Per drawing and paw: (contact column, lowest row) and the paw part's every pixel in the cell (2 x N, the same pixel order every drawing)."""
    base = spacing.R50 if r50 else spacing.R49
    d = json.loads((base / f"{name}.json").read_text(encoding="utf-8"))
    spec = spacing.spec_of(name, r50)
    if spec is None:
        raise SystemExit(f"{name}: no spec (the slide meter reads the part poses)")
    poses, rigs, shifts, rnames = spacing.poses_of(spec, r50)
    out, pix = [], []
    for i in range(len(poses)):
        wp = spacing.world_points(rigs[i], poses[i], shifts[i])
        feet, px = {}, {}
        for nm in FEET.get(rnames[i], []):
            if nm not in rigs[i].ix:
                continue
            q = wp[rigs[i].ix[nm]]
            if q.shape[1] == 0:
                continue
            ymax = float(q[1].max())
            sel = q[1] >= ymax - 1.5
            feet[nm] = (float(q[0][sel].mean()), ymax)
            px[nm] = q
        out.append(feet)
        pix.append(px)
    return d, out, pix


def frame_by_tick(holds: list[int], t: int) -> int:
    u = t % sum(holds)
    for i, h in enumerate(holds):
        u -= h
        if u < 0:
            return i
    return len(holds) - 1


def run(name: str, speed: float, ticks: int, by: str, r50: bool, detail: bool) -> dict:
    d, feet, pix = contacts(name, r50)
    holds = [int(h) for h in d["holds"]]
    total = sum(holds)
    stride = float(d.get("stride_px", speed * total))
    fg: dict[str, float] = {}  # each paw's own floor row: the far paws stand higher in the drawing (perspective), so a paw's floor = its lowest point over the cycle
    for fe in feet:
        for nm, (cx, cy) in fe.items():
            fg[nm] = max(fg.get(nm, -1e9), cy)
    # the SAME pixel of a planted paw is followed through its stance: the paw's lowest pixel when it lands (a paw that rolls onto its toes re-anchors on
    # the new lowest pixel once the old one has lifted more than 2 px; that tick is not counted). Slide = that pixel's move on the floor per tick.
    anchor: dict[str, int] = {}
    prev: dict[str, float] = {}
    land: dict[str, float] = {}
    slide, drift = 0.0, 0.0
    slide_at = ""
    per_tick = []
    for t in range(ticks):
        x = speed * t
        if by == "distance":
            ph = (x / stride) % 1.0
            f = frame_by_tick(holds, int(ph * total + 1e-6))  # float error would repeat a drawing
        else:
            f = frame_by_tick(holds, t)
        now: dict[str, float] = {}
        for nm, (cx, cy) in feet[f].items():
            if cy < fg[nm] - PLANT_PX:
                anchor.pop(nm, None)
                continue
            q = pix[f][nm]
            if nm in anchor and q[1][anchor[nm]] >= fg[nm] - PLANT_PX - 0.5:
                now[nm] = x + float(q[0][anchor[nm]])
            else:
                anchor[nm] = int(q[1].argmax())
                now[nm] = x + float(q[0][anchor[nm]])
                prev.pop(nm, None)
                land[nm] = now[nm]
        for nm, wx in now.items():
            if nm in prev:
                s = abs(wx - prev[nm])
                if s > slide:
                    slide, slide_at = s, f"t{t} {nm} d{f}"
                drift = max(drift, abs(wx - land[nm]))
            else:
                land[nm] = wx
        prev = now
        per_tick.append((t, f, {k: round(v, 1) for k, v in now.items()}))
    if detail:
        for t, f, now in per_tick:
            print(f"  t{t:3d} d{f:2d} {now}")
    planted = [sum(1 for nm, (cx, cy) in feet[i].items() if cy >= fg[nm] - PLANT_PX) for i in range(len(feet))]
    return {"clip": name, "speed": speed, "by": by, "cycle_ticks": total, "stride_px": round(stride, 1), "slide": round(slide, 1), "slide_at": slide_at,
            "drift": round(drift, 1), "planted_per_drawing": planted, "pass": slide <= 2.0}


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("clips", nargs="+")
    ap.add_argument("--r50", action="store_true")
    ap.add_argument("--speed", type=float, default=6.5)
    ap.add_argument("--ticks", type=int, default=48)
    ap.add_argument("--by", default="tick", choices=["tick", "distance"])
    ap.add_argument("--detail", action="store_true")
    ap.add_argument("--stage", action="store_true")
    a = ap.parse_args()
    if a.stage:  # clips the lead has not looked at yet (tools/r50r/staged)
        spacing.R50 = HERE / "staged"
    bad = 0
    for nm in a.clips:
        r = run(nm, a.speed, a.ticks, a.by, a.r50, a.detail)
        print(f"SLIDE {r['clip']} at {r['speed']} px/tick by {r['by']}: cycle {r['cycle_ticks']} ticks, stride {r['stride_px']} px; planted paw slide max "
              f"{r['slide']} px/tick ({r['slide_at']}), drift in one stance max {r['drift']} px; planted paws per drawing {r['planted_per_drawing']} -> "
              f"{'PASS' if r['pass'] else 'FAIL'} (bar <= 2 px)")
        bad += 0 if r["pass"] else 1
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
