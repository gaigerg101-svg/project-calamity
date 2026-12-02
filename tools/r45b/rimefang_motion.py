"""Run 45 lane B: Rimefang's motion, authored on the offline rig (the animation method, step 2) and written as PixelLab custom-skeleton keypoints (step 3).

The rig is PixelLab's own estimate on the chosen body (assets/bosses/rimefang_r45/src/rig_e0.json: 36 joints on the 256x176 padded drawing). Every clip is a list of poses; a pose is
built from the base skeleton by: a body move, a rotation of the front body about the pelvis (rearing, dipping), 2-bone IK for the four legs (feet planted on the ground line or
swung through a path), the tail as a lagging chain, the head and jaw. Eased curves, far legs a quarter cycle behind the near ones, the tail a frame late (secondary motion).

  python tools/r45b/rimefang_motion.py            -> assets/bosses/rimefang_r45/src/motion/<clip>.json (+ an animatic sheet per clip in proofs/r45/b/motion/)
  python tools/r45b/rimefang_motion.py walk       (one clip)
"""
from __future__ import annotations

import json
import math
import os
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "assets/bosses/rimefang_r45/src"
OUT = SRC / ("motion" if int(os.environ.get("R45_CANVAS", "240")) == 240 else "motion176")
import os

CANVAS = int(os.environ.get("R45_CANVAS", "240"))  # 240: the tall canvas (the body of the 176 one stands 88 px lower); 176: the native one (the model draws it best)
W, H = 256, CANVAS
DY = 88.0 if CANVAS == 240 else 0.0
SRC_PAD = "body_e0_pad256x240.png" if CANVAS == 240 else "body_e0_pad256x176.png"

RIG = json.loads((SRC / "rig_e0.json").read_text())
JOINTS = [j["name"] for j in RIG["rig"]]
PARENT = {j["name"]: j["parent"] for j in RIG["rig"]}
Z = {k["label"]: k.get("z_index", 1) for k in RIG["first_frame_keypoints"]}
BASE = {k["label"]: np.array([k["x"] * 256.0, k["y"] * 176.0 + DY]) for k in RIG["first_frame_keypoints"]}

LEGS = {  # leg: (hip, mid, ankle, paw, bend sign: +1 = the mid joint bends toward +x (forward), -1 = backward)
    "nh": ("hip_near_hind", "knee_near_hind", "ankle_near_hind", "paw_near_hind", +1),
    "fh": ("hip_far_hind", "knee_far_hind", "ankle_far_hind", "paw_far_hind", +1),
    "nf": ("shoulder_near_front", "elbow_near_front", "wrist_near_front", "paw_near_front", -1),
    "ff": ("shoulder_far_front", "elbow_far_front", "wrist_far_front", "paw_far_front", -1),
}
GROUND = {k: float(BASE[v[3]][1]) for k, v in LEGS.items()}
HEAD = ["head", "nose", "jaw", "fang_tip"]
FRONT_BODY = ["chest", "neck"] + HEAD + ["shoulder_near_front", "elbow_near_front", "wrist_near_front", "paw_near_front",
                                           "shoulder_far_front", "elbow_far_front", "wrist_far_front", "paw_far_front", "spine_3", "spine_4", "spine_5", "spine_6"]
TAIL = [f"tail_{i}" for i in range(1, 8)]
SPINE = [f"spine_{i}" for i in range(1, 7)]
PELVIS = "pelvis"


def ease(t: float) -> float:
    t = max(0.0, min(1.0, t))
    return t * t * (3 - 2 * t)


def lerp(a, b, t):
    return a + (np.asarray(b) - a) * t


def rot(v: np.ndarray, deg: float) -> np.ndarray:
    a = math.radians(deg)
    c, s = math.cos(a), math.sin(a)
    return np.array([v[0] * c - v[1] * s, v[0] * s + v[1] * c])


class Pose:
    def __init__(self) -> None:
        self.p = {k: v.copy() for k, v in BASE.items()}

    def move(self, names, d) -> None:
        for n in names:
            self.p[n] = self.p[n] + np.asarray(d)

    def rotate(self, names, pivot: str, deg: float) -> None:
        """deg > 0 turns clockwise on screen (y is down)."""
        c = self.p[pivot].copy()
        for n in names:
            self.p[n] = c + rot(self.p[n] - c, deg)

    def ik(self, leg: str, paw_target, lift_rot: float = 0.0) -> None:
        """2-bone IK on hip->mid->ankle; the paw keeps its rest offset from the ankle (rotated by lift_rot)."""
        hip, mid, ank, paw, side = LEGS[leg]
        l1 = float(np.linalg.norm(BASE[mid] - BASE[hip]))
        l2 = float(np.linalg.norm(BASE[ank] - BASE[mid]))
        off = rot(BASE[paw] - BASE[ank], lift_rot)
        tgt = np.asarray(paw_target, float) - off
        h = self.p[hip]
        d = tgt - h
        dist = float(np.linalg.norm(d))
        dist = max(abs(l1 - l2) + 0.5, min(l1 + l2 - 0.5, dist))
        d = d / (np.linalg.norm(d) + 1e-9) * dist
        a = (l1 * l1 + dist * dist - l2 * l2) / (2 * l1 * dist)
        ang = math.acos(max(-1.0, min(1.0, a)))
        base_dir = math.atan2(d[1], d[0])
        cands = [h + l1 * np.array([math.cos(base_dir + s * ang), math.sin(base_dir + s * ang)]) for s in (1, -1)]
        # the knee bends toward `side` (+x forward for the hind legs, -x backward for the elbows)
        knee = cands[0] if (cands[0][0] - cands[1][0]) * side > 0 else cands[1]
        self.p[mid] = knee
        self.p[ank] = h + d
        self.p[paw] = h + d + off

    def tail_wave(self, base_ang: float, wave: float, phase: float, lag: float = 0.5) -> None:
        """The tail chain: each link turns a little more than the one before it, a little later."""
        for i, n in enumerate(TAIL[:-1]):
            a = base_ang + wave * math.sin(phase - i * lag)
            self.rotate(TAIL[i + 1:], n, a)

    def jaw(self, deg: float) -> None:
        self.rotate(["jaw", "fang_tip"], "head", deg)

    def keypoints(self) -> list[dict]:
        return [{"label": n, "x": round(min(0.995, max(0.005, float(self.p[n][0]) / W)), 3), "y": round(min(0.995, max(0.005, float(self.p[n][1]) / H)), 3), "z_index": Z[n]} for n in JOINTS]


def base_front(pose: Pose, dy: float, front_deg: float, spine_follow: bool = True) -> None:
    """Dip / lift the front body: it turns about the pelvis (deg < 0 = up), and the first crest joints follow a little."""
    pose.rotate(FRONT_BODY, PELVIS, front_deg)
    pose.rotate(["spine_1", "spine_2"], PELVIS, front_deg * 0.35)
    pose.move(list(pose.p.keys()), (0.0, dy))


def planted(pose: Pose, legs=("nh", "fh", "nf", "ff"), dx: dict | None = None) -> None:
    for k in legs:
        paw = BASE[LEGS[k][3]].copy()
        paw[1] = GROUND[k]
        if dx:
            paw[0] += dx.get(k, 0.0)
        pose.ik(k, paw)


# ---------------------------------------------------------------------------------------------- clips
def clip_walk(n: int = 8) -> list[Pose]:
    """A prowl, lateral-sequence gait: near hind, near front, far hind, far front, a quarter cycle apart. Stance 62 %, half stride 17.5 px (the data's walk speed)."""
    out = []
    A, lift_h, stance = 17.5, 11.0, 0.62
    order = {"nh": 0.0, "nf": 0.25, "fh": 0.5, "ff": 0.75}
    for i in range(n):
        ph = i / n
        pz = Pose()
        bob = -1.6 * abs(math.sin(2 * math.pi * ph * 2 + 0.6)) + 0.8
        base_front(pz, bob, 1.5 * math.sin(2 * math.pi * ph * 2 + 1.0) - 1.0)  # a stalking forward lean
        pz.move(HEAD + ["neck"], (0.0, 2.5))  # the head carried low
        pz.rotate(HEAD, "neck", 3.0 * math.sin(2 * math.pi * (ph - 0.1)))  # the head lags the shoulders
        pz.jaw(2.0)
        for k, off in order.items():
            u = (ph - off) % 1.0
            paw = BASE[LEGS[k][3]].copy()
            if u < stance:  # stance: the paw slides back at ground speed
                f = u / stance
                paw[0] += A - 2 * A * f
                paw[1] = GROUND[k]
                lr = 0.0
            else:  # swing: up, forward, down
                f = (u - stance) / (1 - stance)
                paw[0] += -A + 2 * A * ease(f)
                paw[1] = GROUND[k] - lift_h * math.sin(math.pi * f)
                lr = -25.0 * math.sin(math.pi * f)
            pz.ik(k, paw, lr)
        pz.tail_wave(-2.0, 5.0, 2 * math.pi * (ph - 0.15), 0.55)
        out.append(pz)
    return out


def clip_swipe() -> list[Pose]:
    """12 frames, a LOW rake (a raised paw in a side view hides on the shoulder and the model draws a lump): 0-4 wind-up (weight back, the near fore paw drawn back along the stone, head down, jaw tight),
    5-7 strike (the paw sweeps forward along the floor, the body lunges, the jaw snarls), 8-11 recover."""
    out = []
    for i in range(12):
        pz = Pose()
        if i <= 4:
            f = ease(i / 4)
            base_front(pz, lerp(0.0, 5.0, f), lerp(0.0, 9.0, f))
            pz.move(["pelvis"] + TAIL + SPINE[:2] + ["hip_near_hind", "hip_far_hind"], (lerp(0.0, -6.0, f), 0.0))
            paw_x = lerp(0.0, -30.0, f)
            paw_y = lerp(0.0, 16.0, f)
            jaw = lerp(0.0, 6.0, f)
            lr = lerp(0.0, -20.0, f)
            lunge = lerp(0.0, -4.0, f)
        elif i <= 7:
            e = ease((i - 4) / 3)
            base_front(pz, lerp(5.0, 7.0, e), lerp(9.0, 14.0, e))
            paw_x = lerp(-30.0, 66.0, e)
            paw_y = lerp(16.0, 4.0, e) + 14.0 * math.sin(math.pi * e)
            jaw = lerp(6.0, 24.0, e)
            lr = lerp(-20.0, 25.0, e)
            lunge = lerp(-4.0, 14.0, e)
        else:
            e = ease((i - 7) / 4)
            base_front(pz, lerp(7.0, 0.0, e), lerp(14.0, 0.0, e))
            paw_x = lerp(66.0, 12.0, e)
            paw_y = lerp(4.0, 0.0, e)
            jaw = lerp(24.0, 0.0, e)
            lr = lerp(25.0, 0.0, e)
            lunge = lerp(14.0, 4.0, e)
        pz.move(list(pz.p.keys()), (lunge, 0.0))
        pz.jaw(jaw)
        planted(pz, ("nh", "fh", "ff"), {"nh": -2.0 - lunge * 0.5, "fh": 2.0 - lunge * 0.5, "ff": 4.0})
        tgt = BASE["paw_near_front"].copy()
        tgt[0] += paw_x
        tgt[1] = GROUND["nf"] - paw_y
        pz.ik("nf", tgt, lr)
        pz.tail_wave(lerp(-3.0, -6.0, min(1.0, i / 6)), 4.0, i * 0.5, 0.5)
        out.append(pz)
    return out

def _rear(pz: Pose, f: float, paws_up: float) -> None:
    """Rear up on the hind legs: f 0..1 = how far (the front body turns up about the pelvis, the paws lift)."""
    base_front(pz, lerp(0.0, 8.0, f), lerp(0.0, -44.0, f))
    pz.rotate(HEAD, "neck", lerp(0.0, -14.0, f))


def clip_roar() -> list[Pose]:
    """12 frames: 0-4 rear up, head back; 5-7 the roar (jaw wide, chest out, crest flared); 8-11 down on four legs."""
    out = []
    for i in range(12):
        pz = Pose()
        if i <= 4:
            f = ease(i / 4)
        elif i <= 7:
            f = 1.0
        else:
            f = 1.0 - ease((i - 7) / 4)
        _rear(pz, f, 1.0)
        jaw = lerp(0.0, 38.0, ease((i - 3) / 3)) if 3 <= i <= 7 else (lerp(38.0, 0.0, ease((i - 7) / 3)) if i > 7 else 0.0)
        pz.jaw(jaw)
        if 5 <= i <= 7:
            pz.move(["head", "nose", "jaw", "fang_tip", "neck"], (2.0 * (i - 5), -2.0))  # the head thrown back on the roar
        # hind legs stay planted, the front legs fold up as the body lifts
        planted(pz, ("nh", "fh"))
        for k, hold in (("nf", (-4.0, 36.0)), ("ff", (4.0, 30.0))):
            tgt = BASE[LEGS[k][3]].copy()
            tgt[0] += lerp(0.0, 20.0 + hold[0], f)
            tgt[1] = GROUND[k] - lerp(0.0, hold[1] + 16.0, f)
            pz.ik(k, tgt, lerp(0.0, 40.0, f))
        pz.move(TAIL, (0.0, lerp(0.0, 6.0, f)))
        pz.tail_wave(lerp(0.0, 5.0, f), 3.0, i * 0.6, 0.5)
        out.append(pz)
    return out


def clip_slam() -> list[Pose]:
    """12 frames: 0-4 rear up high (paws over its head), 5-7 both fore paws slam down (the body drops forward, shoulders turn down hard), 8-11 recover."""
    out = []
    for i in range(12):
        pz = Pose()
        if i <= 4:
            f = ease(i / 4)
            _rear(pz, f, 1.0)
            ang_front = lerp(0.0, -46.0, f)
            paw_lift = f
            dx = 0.0
            jaw = lerp(0.0, 14.0, f)
        elif i <= 7:
            e = ease((i - 4) / 3)
            base_front(pz, lerp(8.0, 10.0, e), lerp(-44.0, 16.0, e))
            pz.rotate(HEAD, "neck", lerp(-14.0, 6.0, e))
            pz.move(list(pz.p.keys()), (lerp(0.0, 14.0, e), 0.0))
            paw_lift = 1.0 - e
            dx = lerp(0.0, 14.0, e)
            jaw = lerp(14.0, 30.0, e)
        else:
            e = ease((i - 7) / 4)
            base_front(pz, lerp(10.0, 0.0, e), lerp(16.0, 0.0, e))
            pz.move(list(pz.p.keys()), (lerp(14.0, 6.0, e), 0.0))
            paw_lift = 0.0
            dx = lerp(14.0, 6.0, e)
            jaw = lerp(30.0, 0.0, e)
        pz.jaw(jaw)
        planted(pz, ("nh", "fh"), {"nh": 0.0 + dx * 0.0, "fh": 0.0})
        for k, sx in (("nf", 0.0), ("ff", 10.0)):
            tgt = BASE[LEGS[k][3]].copy()
            if i <= 4:
                tgt[0] += lerp(0.0, 24.0 + sx, paw_lift)
                tgt[1] = GROUND[k] - lerp(0.0, 62.0, paw_lift)
            elif i <= 7:
                tgt[0] += 24.0 + sx - lerp(0.0, 8.0, ease((i - 4) / 3)) + dx
                tgt[1] = GROUND[k] - lerp(62.0, 0.0, ease((i - 4) / 3))
            else:
                tgt[0] += 16.0 + sx + lerp(0.0, 4.0, ease((i - 7) / 4)) + dx
                tgt[1] = GROUND[k]
            pz.ik(k, tgt, lerp(0.0, 30.0, paw_lift))
        pz.tail_wave(lerp(0.0, 4.0, paw_lift) - 2.0, 3.0, i * 0.7, 0.5)
        out.append(pz)
    return out


def clip_pounce() -> list[Pose]:
    """9 frames, the body stays inside the canvas (the code carries it along the arc; the flight drawing is baked at 11 angles later): 0-3 crouch and coil (belly low, hind legs gathered,
    head low, tail up), 4 the stretched flight pose (raised, front legs reaching, hind legs trailing), 5-8 land (fore paws reach down, absorb, settle)."""
    out = []
    for i in range(9):
        pz = Pose()
        if i <= 3:
            f = ease((i + 1) / 4)
            base_front(pz, lerp(0.0, 16.0, f), lerp(0.0, 9.0, f))
            pz.move(["pelvis"] + TAIL + SPINE[:2] + ["hip_near_hind", "hip_far_hind"], (0.0, lerp(0.0, 10.0, f)))
            pz.move(HEAD + ["neck"], (lerp(0.0, 4.0, f), lerp(0.0, 4.0, f)))
            planted(pz, ("nh", "fh"), {"nh": lerp(0.0, 14.0, f), "fh": lerp(0.0, 12.0, f)})
            planted(pz, ("nf", "ff"), {"nf": lerp(0.0, -8.0, f), "ff": lerp(0.0, -8.0, f)})
            pz.tail_wave(lerp(0.0, -8.0, f), 2.0, i * 0.4, 0.5)
            pz.jaw(lerp(0.0, 8.0, f))
        elif i == 4:  # the flight pose: a long horizontal body, raised
            base_front(pz, -30.0, -8.0)
            pz.move(["pelvis"] + TAIL + SPINE[:2] + ["hip_near_hind", "hip_far_hind"], (-4.0, -4.0))
            for k, ox, oy in (("nh", -26.0, 38.0), ("fh", -14.0, 34.0)):
                tgt = BASE[LEGS[k][3]].copy()
                tgt[0] += ox
                tgt[1] = GROUND[k] - oy - 24.0
                pz.ik(k, tgt, 55.0)
            for k, ox, oy in (("nf", 30.0, 46.0), ("ff", 38.0, 40.0)):
                tgt = BASE[LEGS[k][3]].copy()
                tgt[0] += ox
                tgt[1] = GROUND[k] - oy - 24.0
                pz.ik(k, tgt, -30.0)
            pz.tail_wave(8.0, 3.0, 2.0, 0.5)
            pz.jaw(30.0)
        else:
            f = ease((i - 4) / 4)  # 5..8 -> 0.25 .. 1.0
            base_front(pz, lerp(10.0, 0.0, f) + (6.0 if i == 6 else 0.0), lerp(8.0, 0.0, f) + (4.0 if i == 6 else 0.0))
            pz.move(list(pz.p.keys()), (lerp(10.0, 6.0, f), lerp(-14.0, 0.0, f)))
            planted(pz, ("nf", "ff"), {"nf": lerp(26.0, 12.0, f), "ff": lerp(32.0, 16.0, f)})
            planted(pz, ("nh", "fh"), {"nh": lerp(10.0, 4.0, f), "fh": lerp(14.0, 6.0, f)})
            pz.tail_wave(lerp(8.0, -2.0, f), 4.0, i * 0.6, 0.5)
            pz.jaw(lerp(22.0, 0.0, f))
        out.append(pz)
    return out

def clip_curl() -> list[Pose]:
    """4 frames: it drops, tucks its legs under and bows its head to its chest (then the rolling ball takes over)."""
    out = []
    for i in range(4):
        f = ease((i + 1) / 4)
        pz = Pose()
        base_front(pz, lerp(0.0, 22.0, f), lerp(0.0, 22.0, f))
        pz.move(["pelvis"] + TAIL + SPINE[:2] + ["hip_near_hind", "hip_far_hind"], (0.0, lerp(0.0, 20.0, f)))
        pz.rotate(HEAD, "neck", lerp(0.0, 30.0, f))
        planted(pz, ("nh", "fh"), {"nh": lerp(0.0, 22.0, f), "fh": lerp(0.0, 18.0, f)})
        planted(pz, ("nf", "ff"), {"nf": lerp(0.0, -26.0, f), "ff": lerp(0.0, -22.0, f)})
        pz.tail_wave(lerp(0.0, 16.0, f), 2.0, i, 0.5)
        out.append(pz)
    return out


def clip_death() -> list[Pose]:
    """8 frames: 0 the blow (head jerks up, the body arches back), 1 stagger (the fore legs buckle), 2 the elbows give (shoulders down, hind end still up), 3 the hind legs fold,
    4 the head drops, 5-7 it settles flat on its belly, paws sprawled, tail down, chin on the stone."""
    out = []
    spec = [  # front_deg, dy_front, rump_dy, head_deg, paws spread (fore forward px), jaw
        (-9.0, -3.0, 0.0, -18.0, 4.0, 26.0),
        (6.0, 4.0, 0.0, 8.0, 10.0, 22.0),
        (16.0, 14.0, 2.0, 18.0, 22.0, 16.0),
        (14.0, 22.0, 12.0, 20.0, 30.0, 12.0),
        (12.0, 28.0, 22.0, 28.0, 34.0, 8.0),
        (10.0, 31.0, 28.0, 30.0, 38.0, 6.0),
        (9.0, 32.0, 30.0, 32.0, 40.0, 4.0),
        (9.0, 32.0, 31.0, 32.0, 40.0, 4.0),
    ]
    for i, (fd, dyf, dyr, hd, spread, jaw) in enumerate(spec):
        pz = Pose()
        base_front(pz, dyf, fd)
        pz.move(["pelvis"] + TAIL + SPINE[:2] + ["hip_near_hind", "hip_far_hind"], (0.0, dyr - dyf))
        pz.rotate(HEAD, "neck", hd)
        pz.jaw(jaw)
        planted(pz, ("nh", "fh"), {"nh": lerp(0.0, 8.0 * min(1.0, i / 5), 1), "fh": lerp(0.0, 12.0 * min(1.0, i / 5), 1)})
        for k, sx in (("nf", 0.0), ("ff", 6.0)):
            tgt = BASE[LEGS[k][3]].copy()
            tgt[0] += spread + sx
            tgt[1] = GROUND[k]
            pz.ik(k, tgt, 0.0)
        pz.tail_wave(lerp(0.0, 14.0, min(1.0, i / 5)), 2.0, i * 0.4, 0.5)
        out.append(pz)
    return out


def _ball_pose(cx: float, cy: float, deg: float, tuck: float = 1.0, wob: float = 0.0) -> "Pose":
    """The curled leopard as a ball about (cx, cy): spine on the top arc, the head tucked under the chest, the tail wrapped along the belly, the four legs folded in; the whole ball turned `deg`
    (clockwise on screen, y down); `wob` swaps the folded paws a little from drawing to drawing (so the limbs and the tail change sides as it tumbles, not one still turned)."""
    pz = Pose()
    loc = {  # local coordinates, x right / y down, radius ~38 px
        "pelvis": (-24, 2), "tail_1": (-30, 14), "tail_2": (-22, 27), "tail_3": (-8, 34), "tail_4": (8, 35), "tail_5": (21, 30), "tail_6": (29, 21), "tail_7": (31, 11),
        "spine_1": (-33, -10), "spine_2": (-26, -24), "spine_3": (-10, -35), "spine_4": (8, -36), "spine_5": (23, -28), "spine_6": (31, -16),
        "chest": (24, -2), "neck": (31, 6), "head": (25, 19), "nose": (12, 25), "jaw": (20, 26), "fang_tip": (14, 31),
        "hip_near_hind": (-21, 1), "knee_near_hind": (-9, 9), "ankle_near_hind": (3, 7), "paw_near_hind": (11, 13),
        "hip_far_hind": (-19, 4), "knee_far_hind": (-7, 15), "ankle_far_hind": (5, 17), "paw_far_hind": (13, 21),
        "shoulder_near_front": (17, -7), "elbow_near_front": (9, 5), "wrist_near_front": (-1, 11), "paw_near_front": (-9, 15),
        "shoulder_far_front": (22, -4), "elbow_far_front": (14, 8), "wrist_far_front": (4, 18), "paw_far_front": (-4, 22),
    }
    for n, (x, y) in loc.items():
        pz.p[n] = np.array([cx, cy]) + rot(np.array([float(x), float(y)]) * tuck, deg)
    # the folded paws and the tail tip swap sides a little, drawing to drawing
    for n, k in (("paw_near_hind", 1.0), ("paw_far_hind", -1.0), ("paw_near_front", -1.0), ("paw_far_front", 1.0)):
        pz.p[n] = pz.p[n] + rot(np.array([5.0 * wob * k, -4.0 * wob * k]), deg)
    for i, n in enumerate(TAIL[3:]):
        pz.p[n] = pz.p[n] + rot(np.array([-4.0 * wob, 5.0 * wob * (i % 2 * 2 - 1)]), deg)
    return pz


def clip_roll() -> list[Pose]:
    """15 frames (the model's most) of the rolling curl (Run 45, GG: "boss roll animation or trail looks bad"): 3 curl-in drawings from the stand (the body drops, the legs tuck, the head bows, the tail wraps), a TUMBLE of 8 drawings
    (the curled body turned 0, 45 .. 315 deg with the paws and the tail swapping sides each time), 4 uncurl drawings back to the stand (the reverse, landing on all four paws)."""
    cx, cy = 128.0, 100.0
    out: list[Pose] = []
    for i in range(3):  # curl in: the standing skeleton blends into the ball
        f = ease((i + 1) / 3)
        a, b = Pose(), _ball_pose(cx, cy + lerp(14.0, 0.0, f), lerp(0.0, 0.0, f), lerp(0.7, 1.0, f))
        pz = Pose()
        for n in JOINTS:
            pz.p[n] = lerp(a.p[n], b.p[n], f)
        out.append(pz)
    for k in range(8):  # tumble
        out.append(_ball_pose(cx, cy, 45.0 * k, 1.0, wob=math.sin(k * 1.3)))
    for i in range(4):  # uncurl: from the ball (turned a full circle) back to the stand
        f = ease((i + 1) / 4)
        a, b = _ball_pose(cx, cy, 360.0, 1.0), Pose()
        pz = Pose()
        for n in JOINTS:
            pz.p[n] = lerp(a.p[n], b.p[n], f)
        out.append(pz)
    return out


CLIPS = {"walk": clip_walk, "swipe": clip_swipe, "roar": clip_roar, "slam": clip_slam, "pounce": clip_pounce, "curl": clip_curl, "death": clip_death, "roll": clip_roll}


# ---------------------------------------------------------------------------------------------- output
def animatic(poses: list[Pose], path: Path, scale: int = 2, cols: int = 6) -> None:
    src = Image.open(SRC / SRC_PAD).convert("RGBA")
    ghost = Image.new("RGBA", src.size, (20, 18, 30, 255))
    s2 = src.copy()
    s2.putalpha(src.getchannel("A").point(lambda a: 110 if a else 0))
    ghost.alpha_composite(s2)
    rows = (len(poses) + cols - 1) // cols
    sheet = Image.new("RGB", (cols * W * scale, rows * H * scale), (14, 12, 22))
    col = {"near": (255, 170, 60), "far": (90, 150, 255), "mid": (230, 230, 230)}
    side = {j["name"]: j["side"] for j in RIG["rig"]}
    for i, pz in enumerate(poses):
        im = ghost.copy().convert("RGB")
        d = ImageDraw.Draw(im)
        for n in JOINTS:
            par = PARENT[n]
            if par is None:
                continue
            a, b = pz.p[par], pz.p[n]
            d.line([tuple(a), tuple(b)], fill=col[side[n]], width=2)
        for n in JOINTS:
            x, y = pz.p[n]
            d.point((x, y), fill=(255, 255, 255))
        d.line([(0, GROUND["nf"] + 2), (W, GROUND["nf"] + 2)], fill=(80, 80, 110))
        im = im.resize((W * scale, H * scale), Image.NEAREST)
        sheet.paste(im, ((i % cols) * W * scale, (i // cols) * H * scale))
    path.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(path)


def main(argv: list[str]) -> None:
    names = argv or list(CLIPS)
    OUT.mkdir(parents=True, exist_ok=True)
    for n in names:
        poses = CLIPS[n]()
        (OUT / f"{n}.json").write_text(json.dumps([p.keypoints() for p in poses], separators=(",", ":")))
        animatic(poses, ROOT / f"proofs/r45/b/motion/{n}_animatic.png", 2, 4 if len(poses) > 4 else len(poses))
        print(n, len(poses), "frames")


if __name__ == "__main__":
    main(sys.argv[1:])
