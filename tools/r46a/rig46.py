"""Run 46 lane A: Rimefang's motion authored on the offline rig as CONTINUOUS curves over 60 Hz ticks, then sampled densely
(one distinct skeleton every 2-4 ticks) into PixelLab `animate_with_skeleton_v3` calls of <= 15 frames.

What is new against Run 45 (tools/r45b/rimefang_motion.py, whose Pose / IK / tail chain this reuses):
  * a move is a set of keyed parameter tracks (body drop, front pitch, each paw's target, tail angle, jaw ...) with easing,
    evaluated at any tick, so the sample rate is a choice (15-20 drawings/s), not "one pose per key";
  * the tail and the crest are evaluated LATE (tail 3-6 ticks behind the body: overlap / follow-through);
  * a long move is split at a neutral point into calls that ALL start from the approved body (first_frame = body_e0, its own
    skeleton), never chained from a generated frame (red team 2);
  * every call slot is a distinct skeleton (checked: max joint move between neighbours >= 1.5 px).

  python tools/r46a/rig46.py pounce           -> tools/r46a/motion/pounce_<call>.json (+ 3x animatic in proofs/r46/a/rig/)
"""
from __future__ import annotations

import json
import math
import os
import sys
from pathlib import Path

os.environ["R45_CANVAS"] = "176"  # the native 256x176 canvas (Run 45: the model draws it best)
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "r45b"))
import numpy as np  # noqa: E402
from PIL import Image, ImageDraw  # noqa: E402

import rimefang_motion as rm  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
OUT = Path(__file__).resolve().parent / "motion"
PROOF = ROOT / "proofs/r46/a/rig"
W, H = rm.W, rm.H
BASE = rm.BASE
LEGS = rm.LEGS
GROUND = rm.GROUND
TAIL = rm.TAIL
SPINE = rm.SPINE


# ------------------------------------------------------------------------------------------------ curves
def smooth(t: float) -> float:
    t = max(0.0, min(1.0, t))
    return t * t * (3 - 2 * t)


def ease_in(t: float) -> float:
    t = max(0.0, min(1.0, t))
    return t * t


def ease_out(t: float) -> float:
    t = max(0.0, min(1.0, t))
    return 1 - (1 - t) * (1 - t)


EASES = {"s": smooth, "i": ease_in, "o": ease_out, "l": lambda t: max(0.0, min(1.0, t))}


class Track:
    """Keys [(tick, value, ease_into_this_key)]; value may be a float or a tuple."""

    def __init__(self, keys: list[tuple]) -> None:
        self.keys = sorted(keys, key=lambda k: k[0])

    def at(self, t: float):
        ks = self.keys
        if t <= ks[0][0]:
            return np.asarray(ks[0][1], float)
        for (t0, v0, *_), (t1, v1, *e) in zip(ks, ks[1:]):
            if t <= t1:
                f = EASES[e[0] if e else "s"]((t - t0) / max(1e-6, t1 - t0))
                return np.asarray(v0, float) + (np.asarray(v1, float) - np.asarray(v0, float)) * f
        return np.asarray(ks[-1][1], float)


def pose_from(tr: dict, t: float) -> rm.Pose:
    """Build one skeleton from the tracks at tick t. Track names:
    drop (body dy, + = down), dx (body dx), pitch (front body turn about the pelvis, + = nose down), hip (pelvis/hips dy),
    nh/fh/nf/ff (paw target offset from its rest paw, (dx, dy)), nh_r.. (paw lift rotation), tail (base angle), tail_w (wave),
    tail_ph (phase), jaw (deg), head (dx, dy) + head_p (head pitch deg). Tail tracks are read at t - tail_lag."""
    pz = rm.Pose()
    g = lambda k, d=0.0, tt=t: tr[k].at(tt) if k in tr else np.asarray(d, float)  # noqa: E731
    lag = float(tr["tail_lag"].at(t)) if "tail_lag" in tr else 4.0
    hip = float(g("hip"))
    rm.base_front(pz, 0.0, float(g("pitch")))
    pz.move(["pelvis"] + TAIL + SPINE[:2] + ["hip_near_hind", "hip_far_hind"], (0.0, hip))
    if "head" in tr:
        pz.move(rm.HEAD + ["neck"], tuple(g("head", (0, 0))))
    if "head_p" in tr:
        pz.rotate(rm.HEAD, "neck", float(g("head_p")))
    drop = float(g("drop"))
    dx = float(g("dx"))
    pz.move(list(pz.p.keys()), (dx, drop))
    for k in ("nh", "fh", "nf", "ff"):
        off = g(k, (0.0, 0.0))
        paw = BASE[LEGS[k][3]].copy()
        paw[1] = GROUND[k]
        paw = paw + off
        pz.ik(k, paw, float(g(k + "_r")))
    tt = t - lag
    pz.tail_wave(float(g("tail", 0.0, tt)), float(g("tail_w", 2.0, tt)), float(g("tail_ph", 0.0, tt)), 0.55)
    pz.jaw(float(g("jaw")))
    if "crest" in tr:  # the ice crest lags the back a little: spine_3..6 pushed back on fast moves
        pz.move(SPINE[2:], tuple(g("crest", (0, 0), t - 2.0)))
    return pz


# ------------------------------------------------------------------------------------------------ the pounce
# F's table (22 Nov 22:40): crouch tell 32 / 18, flight 16 (any angle -60..+60; the code carries the arc), land + claws stuck,
# recover 28. Timeline (first meeting, ticks): 0-32 tell (coil: chest down, hind legs gather, rump wiggle on the peak, tail tip
# flicks), 32-48 flight (push-off 32-36, full stretch 36-42, reach down 42-48), 48-76 land: contact 48, absorb 52-58 (claws in),
# hold low 58-64 with breath + tail swing, rise 64-76 to the stalk stance (= the approved body).
def pounce_tracks() -> dict:
    T, F, L = 32.0, 48.0, 76.0
    return {
        "drop": Track([(0, 0), (8, 3), (26, 15, "s"), (32, 16), (34, 6, "i"), (38, -12, "o"), (44, -10), (48, 2, "i"), (54, 16, "o"), (62, 13), (L, 0, "s")]),
        "pitch": Track([(0, 0), (24, 7), (32, 8), (35, -10, "o"), (40, -6), (46, 8), (48, 10), (54, 7), (64, 4), (L, 0, "s")]),
        "hip": Track([(0, 0), (20, -3), (30, -6), (32, -6), (36, 2, "o"), (44, 0), (52, 2), (58, -2), (L, 0)]),
        "dx": Track([(0, 0), (24, -6), (32, -8), (36, 2, "o"), (48, 8), (58, 6), (L, 0, "s")]),
        "nh": Track([(0, (0, 0)), (24, (16, 0)), (32, (18, 0)), (35, (-10, -6), "o"), (40, (-34, -30)), (45, (-18, -40)), (48, (2, -34)),
                     (52, (10, -10)), (55, (12, 0), "i"), (L, (0, 0), "s")]),
        "fh": Track([(0, (0, 0)), (24, (12, 0)), (32, (14, 0)), (36, (-6, -6), "o"), (41, (-26, -26)), (46, (-10, -36)), (49, (6, -30)),
                     (53, (12, -6)), (56, (12, 0), "i"), (L, (0, 0), "s")]),
        "nf": Track([(0, (0, 0)), (24, (-6, 0)), (32, (-8, 0)), (34, (0, -14), "o"), (38, (26, -46)), (43, (40, -34)), (48, (34, -4), "i"),
                     (52, (30, 0)), (64, (26, 0)), (L, (0, 0), "s")]),
        "ff": Track([(0, (0, 0)), (24, (-6, 0)), (32, (-8, 0)), (35, (4, -16), "o"), (39, (34, -44)), (44, (46, -28)), (49, (38, -2), "i"),
                     (53, (36, 0)), (64, (30, 0)), (L, (0, 0), "s")]),
        "nh_r": Track([(0, 0), (34, 0), (38, 50), (44, 30), (52, 0)]),
        "fh_r": Track([(0, 0), (34, 0), (39, 45), (45, 25), (53, 0)]),
        "nf_r": Track([(0, 0), (32, 0), (38, -40), (44, -20), (48, 0)]),
        "ff_r": Track([(0, 0), (32, 0), (39, -40), (45, -20), (49, 0)]),
        "tail": Track([(0, 0), (20, -6), (30, -8), (34, 4), (40, 12), (48, 6), (56, -10), (66, -4), (L, 0)]),
        "tail_w": Track([(0, 2), (20, 5), (32, 6), (40, 3), (56, 6), (L, 2)]),
        "tail_ph": Track([(0, 0), (L, 9.0, "l")]),
        "tail_lag": Track([(0, 4), (L, 4)]),
        "jaw": Track([(0, 0), (28, 8), (34, 14), (40, 30), (48, 26), (58, 10), (L, 0)]),
        "head": Track([(0, (0, 0)), (28, (5, 6)), (32, (6, 6)), (40, (4, -2)), (48, (2, 4)), (60, (0, 2)), (L, (0, 0))]),
        "crest": Track([(0, (0, 0)), (34, (0, 0)), (38, (-3, 2)), (46, (-2, -1)), (52, (1, 2)), (L, (0, 0))]),
    }


# Sample ticks per call. Call A: the tell + the flight (15 distinct). Call B: the touch-down + recovery (15 distinct).
POUNCE_CALLS = {
    "A": [3, 7, 11, 15, 19, 23, 26, 29, 32, 34, 36, 38, 41, 44, 47],
    "B": [48, 50, 52, 54, 56, 58, 60, 62, 64, 66, 68, 70, 72, 74, 76],
}


CLIPS = {"pounce": (pounce_tracks, POUNCE_CALLS)}


def min_step(poses: list[rm.Pose]) -> float:
    """Smallest 'largest joint move' between neighbouring skeletons (px): every slot must be a distinct pose."""
    best = 1e9
    for a, b in zip(poses, poses[1:]):
        best = min(best, max(float(np.linalg.norm(a.p[n] - b.p[n])) for n in a.p))
    return best


def animatic(poses: list[rm.Pose], path: Path, scale: int = 3, cols: int = 5) -> None:
    src = Image.open(rm.SRC / rm.SRC_PAD).convert("RGBA")
    ghost = Image.new("RGBA", src.size, (20, 18, 30, 255))
    s2 = src.copy()
    s2.putalpha(src.getchannel("A").point(lambda a: 70 if a else 0))
    ghost.alpha_composite(s2)
    rows = (len(poses) + cols - 1) // cols
    sheet = Image.new("RGB", (cols * W * scale, rows * H * scale), (14, 12, 22))
    col = {"near": (255, 170, 60), "far": (90, 150, 255), "mid": (230, 230, 230)}
    side = {j["name"]: j["side"] for j in rm.RIG["rig"]}
    for i, pz in enumerate(poses):
        im = ghost.copy().convert("RGB").resize((W * scale, H * scale), Image.NEAREST)
        d = ImageDraw.Draw(im)
        for n in rm.JOINTS:
            par = rm.PARENT[n]
            if par is None:
                continue
            a, b = pz.p[par] * scale, pz.p[n] * scale
            d.line([tuple(a), tuple(b)], fill=col[side[n]], width=3)
        d.line([(0, (GROUND["nf"] + 1) * scale), (W * scale, (GROUND["nf"] + 1) * scale)], fill=(80, 80, 110))
        d.text((6, 4), str(i), fill=(255, 255, 255))
        sheet.paste(im, ((i % cols) * W * scale, (i // cols) * H * scale))
    path.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(path)


def build(name: str) -> dict:
    tracks_fn, calls = CLIPS[name]
    tr = tracks_fn()
    OUT.mkdir(parents=True, exist_ok=True)
    info = {}
    for call, ticks in calls.items():
        poses = [pose_from(tr, float(t)) for t in ticks]
        ms = min_step(poses)
        (OUT / f"{name}_{call}.json").write_text(json.dumps([p.keypoints() for p in poses], separators=(",", ":")))
        animatic(poses, PROOF / f"{name}_{call}_animatic3x.png")
        info[call] = {"frames": len(poses), "ticks": ticks, "min_joint_step_px": round(ms, 2)}
        print(name, call, len(poses), "frames, min joint step", round(ms, 2), "px")
    base = [{"label": k["label"], "x": k["x"], "y": k["y"], "z_index": k.get("z_index", 1)} for k in rm.RIG["first_frame_keypoints"]]
    (OUT / "first_frame_keypoints.json").write_text(json.dumps(base, separators=(",", ":")))
    (OUT / "rig.json").write_text(json.dumps(rm.RIG["rig"], separators=(",", ":")))
    (OUT / f"{name}_plan.json").write_text(json.dumps(info, indent=1))
    return info


if __name__ == "__main__":
    for n in (sys.argv[1:] or list(CLIPS)):
        build(n)
