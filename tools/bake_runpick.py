#!/usr/bin/env python3
"""Foot-locked run drawing times (night 01, art lane).

Reads a stride-1 bake of a run loop (sockets only), finds the clip times at which the planted foot has moved back by
the same distance every drawing, so that at the game's run speed the planted foot does not slide:

    python tools/bake_runpick.py <bake dir under out/> <run speed px/s> <ticks per drawing> <out job json> [--name run]

The stance foot is the lower foot at each clip frame. Ground travel of the body per clip frame = - d(stance foot x).
Total travel over one cycle D; N = round(D / (speed/60 * hold)) drawings; drawing k sits where the cumulative travel is
k * D / N. The job file lists the (fractional) clip frames; bake it with the same swing, then pack.
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

import numpy as np

BAKE = Path("C:/Users/gaige/calamity-bake/out")


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("src")
    ap.add_argument("speed", type=float)
    ap.add_argument("hold", type=int)
    ap.add_argument("out")
    ap.add_argument("--name", default="run_final")
    ap.add_argument("--clip", default="Sprint_Loop")
    ap.add_argument("--swing", type=float, default=1.0)
    ap.add_argument("--period", type=int, default=0, help="frames in one cycle (default: all but the duplicate last)")
    ap.add_argument("--n", type=int, default=0, help="force the drawing count")
    a = ap.parse_args()
    fr = json.loads((BAKE / a.src / "sockets.json").read_text())["frames"]
    P = a.period or len(fr) - 1
    fl = np.array([f["foot_l"] for f in fr[:P + 1]])
    fr_ = np.array([f["foot_r"] for f in fr[:P + 1]])
    # drawing density per clip frame: while a foot is planted (low and moving back) one drawing per `step` px of
    # backward foot travel; in flight / swing the rest of the drawings are spread evenly in clip time
    step = a.speed / 60.0 * a.hold
    ymax_l, ymax_r = fl[:P, 1].max(), fr_[:P, 1].max()
    w = np.zeros(P)
    planted = np.zeros(P, bool)
    for t in range(P):
        best = 0.0
        for foot, ymax in ((fl, ymax_l), (fr_, ymax_r)):
            back = foot[t, 0] - foot[t + 1, 0]
            if foot[t, 1] > ymax - 3.2 and back > 0.8:
                best = max(best, back)
        if best > 0:
            planted[t] = True
            w[t] = best / step
    total = float(w.sum())
    N = a.n or max(2, int(round(total / max(0.2, planted.mean()) * 0 + 11)))
    free = (N - total) / max(1, int((~planted).sum()))
    if free < 0.02:
        free = 0.02
    w[~planted] = free
    D = np.concatenate([[0.0], np.cumsum(w)])
    total = float(D[-1])
    print(f"cycle {P} clip frames, {int(planted.sum())} planted frames (weight {w[planted].sum():.2f} drawings), free density {free:.3f}/frame -> {N} drawings, game stride {N * step:.0f} px")
    # start at the frame where the stance foot is most forward (a contact pose)
    start = int(np.nonzero(planted)[0][0])
    times = []
    for k in range(N):
        target = D[start] + k * total / N
        if target >= total:
            target -= total
        # invert the cumulative travel (monotone non-decreasing; flat spots pick the earliest frame)
        t = float(np.interp(target, D, np.arange(P + 1)))
        times.append(round(t, 2))
    print("clip frames:", times)
    job = {"jobs": [{"name": a.name, "clip": a.clip, "frames": times, "swing": a.swing}]}
    Path(a.out).write_text(json.dumps(job, indent=1), encoding="utf-8")
    # predicted slide: the planted foot's x change per drawing against the ground step
    return 0


if __name__ == "__main__":
    sys.exit(main())
