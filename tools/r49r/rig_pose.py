"""Run 49 R: the keypoint-to-part converter. A Run 46 / 45 rig Pose (rm.Pose.p: the 36 rig_e0 joints in cell px, with its IK paws, the
rotating front body, the lagging tail chain, the jaw) becomes part transforms {part: {rot, dx, dy}} for tools/r49r/bake.py.

For a part with `joint` J and `bone` [A, B]: its world rotation is the change of the bone A->B between the rest skeleton and the pose, its
world translation puts the pivot (joint J) where the pose has it; the local transform is the parent's world inverse times that (the bake
composes parents first, the same as tools/rig/rig_bake.py). A part with no joint (the crest, the tail links) takes ANGLES only from its bone.
"""
from __future__ import annotations

import json
import math
import sys
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/r45b"))
sys.path.insert(0, str(ROOT / "tools/r46a"))
os_env = __import__("os").environ
os_env.setdefault("R45_CANVAS", "176")
import rimefang_motion as rm  # noqa: E402

RIG_META = ROOT / "tools/r49r/rig/rig.json"

# tail links of the bake (t1..t5) follow these rig_e0 tail bones (angles only; the drawn tail sits elsewhere than the estimated joints)
TAIL_BONES = {"t1": ("tail_1", "tail_2"), "t2": ("tail_2", "tail_3"), "t3": ("tail_3", "tail_4"), "t4": ("tail_4", "tail_5"), "t5": ("tail_5", "tail_7")}
ANGLE_ONLY = {"crest": ("spine_3", "spine_6")}
ANGLE_ONLY.update(TAIL_BONES)


def _ang(v: np.ndarray) -> float:
    return math.atan2(float(v[1]), float(v[0]))


def _mat(rot: float, pivot: np.ndarray, t: np.ndarray) -> np.ndarray:
    c, s = math.cos(rot), math.sin(rot)
    return np.array([[c, -s, pivot[0] + t[0] - (c * pivot[0] - s * pivot[1])], [s, c, pivot[1] + t[1] - (s * pivot[0] + c * pivot[1])], [0, 0, 1]], float)


def convert(P: dict[str, np.ndarray], meta: dict | None = None) -> dict[str, dict[str, float]]:
    meta = meta or json.loads(RIG_META.read_text(encoding="utf-8"))
    parts = {p["name"]: p for p in meta["parts"]}
    B = rm.BASE
    Wm: dict[str, np.ndarray] = {}
    out: dict[str, dict[str, float]] = {}

    def world(name: str) -> np.ndarray:
        if name in Wm:
            return Wm[name]
        p = parts[name]
        par = p["parent"]
        Wp = world(par) if par else np.eye(3)
        pv = np.array(p["pivot"], float)
        bone = p.get("bone")
        if name in ANGLE_ONLY:
            a, b = ANGLE_ONLY[name]
            th = _ang(P[b] - P[a]) - _ang(B[b] - B[a])
            # angles only: rotate about the pivot, in the parent's frame, no translation of its own
            thp = math.atan2(Wp[1, 0], Wp[0, 0])
            loc = th - thp
            m = _mat(loc, pv, np.zeros(2))
            out[name] = {"rot": math.degrees(_wrap(loc)), "dx": 0.0, "dy": 0.0}
            Wm[name] = Wp @ m
            return Wm[name]
        j = p["joint"]
        if bone:
            a, b = bone
            th = _ang(P[b] - P[a]) - _ang(B[b] - B[a])
        else:
            th = 0.0
        Wt = _mat(th, B[j], P[j] - B[j])  # rotate about the rest joint, then move the joint to the pose joint
        # world W maps rest -> pose; local M = Wp^-1 W  (M(p) = pv + t + R(a)(p - pv))
        M = np.linalg.inv(Wp) @ Wt
        a_loc = math.atan2(M[1, 0], M[0, 0])
        mv = M @ np.array([pv[0], pv[1], 1.0])
        out[name] = {"rot": math.degrees(_wrap(a_loc)), "dx": float(mv[0] - pv[0]), "dy": float(mv[1] - pv[1])}
        Wm[name] = Wp @ _mat(a_loc, pv, np.array([mv[0] - pv[0], mv[1] - pv[1]]))
        return Wm[name]

    for p in meta["parts"]:
        world(p["name"])
    return out


def _wrap(a: float) -> float:
    while a > math.pi:
        a -= 2 * math.pi
    while a < -math.pi:
        a += 2 * math.pi
    return a
