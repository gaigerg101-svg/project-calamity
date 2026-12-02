#!/usr/bin/env python3
"""Run 25 lane A (A4): the running-guard skeleton poses for animate_with_skeleton_v3 (the Run 24 method: the guard's upper body on the
run's stride). Reads assets/wip/hero_pixellab/r25/guard_run/kp_*.json (estimate_skeleton results), writes poses_<weapon>_<cand>.json.
  python tools/r25/a_guard_poses.py
Candidates: A = the stride as drawn, lean 3 %; B = same poses (another seed); C = lean 6 % and a 15 % wider stride."""
from __future__ import annotations

import copy
import json
from pathlib import Path

D = Path(__file__).resolve().parents[2] / "assets" / "wip" / "hero_pixellab" / "r25" / "guard_run"
UPPER = ["NOSE", "NECK", "RIGHT SHOULDER", "RIGHT ELBOW", "RIGHT ARM", "LEFT SHOULDER", "LEFT ELBOW", "LEFT ARM", "RIGHT EYE", "LEFT EYE", "RIGHT EAR", "LEFT EAR"]
HEAD = ["NOSE", "RIGHT EYE", "LEFT EYE", "RIGHT EAR", "LEFT EAR", "NECK"]
LEGS = {"RIGHT": ["RIGHT HIP", "RIGHT KNEE", "RIGHT LEG"], "LEFT": ["LEFT HIP", "LEFT KNEE", "LEFT LEG"]}


def kp(name: str) -> dict:
    return {k["label"]: k for k in json.loads((D / f"kp_{name}.json").read_text())["keypoints"]}


def to_px(p: dict, w: int, h: int) -> tuple[float, float]:
    return p["x"] * w, p["y"] * h


def hips(s: dict, w: int, h: int) -> tuple[float, float]:
    a, b = to_px(s["RIGHT HIP"], w, h), to_px(s["LEFT HIP"], w, h)
    return (a[0] + b[0]) / 2, (a[1] + b[1]) / 2


def pose(guard: dict, gw: int, gh: int, run: dict, swap: bool, lean: float, wide: float, bob: float) -> list[dict]:
    """The guard's upper body over the run frame's legs (run frames are 96 x 96: scaled into the guard's canvas by pixels)."""
    gx, gy = hips(guard, gw, gh)
    rx, ry = hips(run, 96, 96)
    out: list[dict] = []
    for lab in UPPER:
        x, y = to_px(guard[lab], gw, gh)
        x += lean * (gy - y) * (1.0 if lab in HEAD or "SHOULDER" in lab else 0.7)  # lean the upper body forward (east), more at the top
        y -= bob
        out.append({"label": lab, "x": round(x / gw, 4), "y": round(y / gh, 4), "z_index": guard[lab].get("z_index", 0)})
    for side in ("RIGHT", "LEFT"):
        src = ("LEFT" if side == "RIGHT" else "RIGHT") if swap else side
        hip_r = to_px(run[f"{src} HIP"], 96, 96)
        hip_g = to_px(guard[f"{side} HIP"], gw, gh)
        for j, lab in enumerate(LEGS[side]):
            sx, sy = to_px(run[LEGS[src][j]], 96, 96)
            dx, dy = (sx - hip_r[0]) * (1.0 + wide), sy - hip_r[1]
            x = hip_g[0] + dx if j else hip_g[0]
            y = hip_g[1] + dy - (gy - ry) * 0.0 if j else hip_g[1]
            if j:  # the legs hang from his hip as in the run (the floor kept: the run's ankles are on the same padded floor line)
                y = (hip_g[1] - bob) + dy + (gy - ry) * -1.0 + (gy - ry)
            else:
                y = hip_g[1] - bob
            out.append({"label": lab, "x": round(x / gw, 4), "y": round(y / gh, 4), "z_index": guard[lab].get("z_index", 0)})
    return out


def main() -> int:
    runs = {"contact": kp("run2"), "pass": kp("run0")}
    for weapon, gw, gh in (("arcanum", 96, 96), ("bow", 128, 112)):
        g = kp(f"{weapon}_guard")
        for cand, lean, wide in (("A", 0.03, 0.0), ("B", 0.03, 0.0), ("C", 0.06, 0.15)):
            frames = [pose(g, gw, gh, runs["contact"], False, lean, wide, 0.0), pose(g, gw, gh, runs["pass"], False, lean, wide, 1.0),
                      pose(g, gw, gh, runs["contact"], True, lean, wide, 0.0), pose(g, gw, gh, runs["pass"], True, lean, wide, 1.0)]
            (D / f"poses_{weapon}_{cand}.json").write_text(json.dumps(frames))
            print(weapon, cand, "ankles", [(round(next(p for p in f if p["label"] == "RIGHT LEG")["y"] * gh, 1), round(next(p for p in f if p["label"] == "LEFT LEG")["y"] * gh, 1)) for f in frames])
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
