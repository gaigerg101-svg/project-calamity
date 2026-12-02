"""Run 27 lane S: Seren's motion, authored as eased curves on her 18-joint skeleton (the rig-driven skeleton method, docs/design/ANIM_PIPELINE.md):
the base pose comes from estimate_skeleton on her drawing; every clip is a list of poses (hip root, torso lean, ankle and wrist targets solved with
two-bone IK so limb lengths never change, head kept upright). Writes <out>/<clip>.json (keypoints for animate_with_skeleton_v3, fractions of the
canvas) and <out>/<clip>_anim.png (the animatic: stick figures at 3x, one frame a cell) to judge timing and arcs before a generation is spent.

python tools/r27/s_motion.py <base_keypoints.json> <out_dir> [clip ...]
Facing east: RIGHT = near limbs, LEFT = far limbs (her sword hand is the far LEFT arm in the drawing)."""
from __future__ import annotations

import json
import math
import os
import sys

from PIL import Image, ImageDraw

W, H = 96, 80
LEGS = [("RIGHT HIP", "RIGHT KNEE", "RIGHT LEG"), ("LEFT HIP", "LEFT KNEE", "LEFT LEG")]
ARMS = [("RIGHT SHOULDER", "RIGHT ELBOW", "RIGHT ARM"), ("LEFT SHOULDER", "LEFT ELBOW", "LEFT ARM")]
HEAD = ["NOSE", "RIGHT EYE", "LEFT EYE", "RIGHT EAR", "LEFT EAR"]


def ease(t: float) -> float:
    t = max(0.0, min(1.0, t))
    return t * t * (3 - 2 * t)


def lerp(a: float, b: float, t: float) -> float:
    return a + (b - a) * t


def reach(a: tuple, t: tuple, max_len: float) -> tuple:
    """t pulled in to the limb's reach from a (a limb never stretches): 99 % of the full length at most."""
    d = math.dist(a, t)
    m = max_len * 0.99
    if d <= m:
        return t
    return (a[0] + (t[0] - a[0]) * m / d, a[1] + (t[1] - a[1]) * m / d)


def ik(a: tuple, t: tuple, l1: float, l2: float, bend: float) -> tuple:
    """The middle joint of a two-bone limb from a to target t; bend > 0 puts it on the +x side of the line (knees forward), < 0 behind."""
    dx, dy = t[0] - a[0], t[1] - a[1]
    d = max(1e-3, min(math.hypot(dx, dy), l1 + l2 - 0.05))
    ux, uy = dx / max(math.hypot(dx, dy), 1e-3), dy / max(math.hypot(dx, dy), 1e-3)
    ca = max(-1.0, min(1.0, (l1 * l1 + d * d - l2 * l2) / (2 * l1 * d)))
    ang = math.acos(ca)
    best = None
    for s in (1, -1):
        c, sn = math.cos(s * ang), math.sin(s * ang)
        kx, ky = a[0] + (ux * c - uy * sn) * l1, a[1] + (ux * sn + uy * c) * l1
        cross = dx * (ky - a[1]) - dy * (kx - a[0])  # which side of the line a->t
        side = (kx - (a[0] + ux * l1 * ca)) if abs(ux) < 0.7 else -(ky - (a[1] + uy * l1 * ca))
        if best is None or (side * bend > 0):
            best = (kx, ky)
            if side * bend > 0:
                break
    return best


class Rig:
    def __init__(self, kp: list[dict]):
        self.b = {k["label"]: (k["x"] * W, k["y"] * H) for k in kp}
        self.z = {k["label"]: k.get("z_index", 0) for k in kp}
        b = self.b
        self.hip_c = ((b["RIGHT HIP"][0] + b["LEFT HIP"][0]) / 2, (b["RIGHT HIP"][1] + b["LEFT HIP"][1]) / 2)
        self.len = {}
        for limb in LEGS + ARMS:
            self.len[limb[1]] = math.dist(b[limb[0]], b[limb[1]])
            self.len[limb[2]] = math.dist(b[limb[1]], b[limb[2]])

    def pose(self, root=(0.0, 0.0), lean=0.0, ankles=None, wrists=None, knee_bend=(1, 1), elbow_bend=(-1, -1), head=(0.0, 0.0)) -> dict:
        """root: hip centre offset px; lean: torso degrees toward +x; ankles / wrists: [(dx, dy) from the base joint] per side (None = base,
        wrists follow the shoulder); head: extra offset of the head points."""
        b = self.b
        out = {}
        hc = (self.hip_c[0] + root[0], self.hip_c[1] + root[1])
        r = math.radians(lean)

        def rot(p):  # a base point above the hips, rotated about the hip centre by the lean, then moved with the root
            x, y = p[0] - self.hip_c[0], p[1] - self.hip_c[1]
            return (hc[0] + x * math.cos(r) - y * math.sin(r), hc[1] + x * math.sin(r) + y * math.cos(r))

        for n in ["NECK", "RIGHT SHOULDER", "LEFT SHOULDER"]:
            out[n] = rot(b[n])
        neck_d = (out["NECK"][0] - b["NECK"][0], out["NECK"][1] - b["NECK"][1])
        for n in HEAD:
            out[n] = (b[n][0] + neck_d[0] + head[0], b[n][1] + neck_d[1] + head[1])
        for i, (hp, kn, an) in enumerate(LEGS):
            out[hp] = (b[hp][0] + root[0], b[hp][1] + root[1])
            off = ankles[i] if ankles else (0.0, 0.0)
            tgt = reach(out[hp], (b[an][0] + off[0], b[an][1] + off[1]), self.len[kn] + self.len[an])
            out[an] = tgt
            out[kn] = ik(out[hp], tgt, self.len[kn], self.len[an], knee_bend[i])
        for i, (sh, el, wr) in enumerate(ARMS):
            sd = (out[sh][0] - b[sh][0], out[sh][1] - b[sh][1])
            off = wrists[i] if wrists else (0.0, 0.0)
            tgt = reach(out[sh], (b[wr][0] + sd[0] + off[0], b[wr][1] + sd[1] + off[1]), self.len[el] + self.len[wr])
            out[wr] = tgt
            out[el] = ik(out[sh], tgt, self.len[el], self.len[wr], elbow_bend[i])
        return out

    def keypoints(self, p: dict) -> list[dict]:
        return [{"label": k, "x": round(min(max(p[k][0] / W, 0.0), 1.0), 4), "y": round(min(max(p[k][1] / H, 0.0), 1.0), 4), "z_index": self.z[k]} for k in self.b]


# ------------------------------------------------------------------ the clips: name -> (action label, [pose kwargs per frame], holds in ticks)
def clips(rg: Rig) -> dict:
    c = {}
    # idle: breathing (6 drawings, 10 ticks each = 1 s): the chest rises 1 px and settles, the sword hand drifts 1 px
    bob = [0, 0, -1, -1, -1, 0]
    c["idle"] = ("idle breathing", [dict(root=(0, 0), lean=0, head=(0, b), wrists=[(0, b), (0.5 * (b != 0), b)]) for b in bob], [10] * 6)
    # walk: 8 drawings, a stride of +-7 px, the body 1 px down at the contacts, arms counter-swing (the sword arm swings less)
    fr = []
    for i in range(8):
        ph = 2 * math.pi * i / 8
        s = math.sin(ph)
        lift_n = max(0.0, math.sin(ph + math.pi / 2)) * 3  # the near foot lifts on its pass
        lift_f = max(0.0, math.sin(ph - math.pi / 2)) * 3
        fr.append(dict(root=(0, -1 + abs(math.cos(ph)) * 1), lean=3, ankles=[(7 * s, -lift_n), (-7 * s, -lift_f)],
                       wrists=[(-5 * s, -abs(s)), (3 * s, 0)]))
    c["walk"] = ("walk", fr, [6] * 8)
    # run: 8 drawings, +-11 px stride, a 12 degree lean, knees high, arms pumping, a flight drawing up 2 px
    fr = []
    for i in range(8):
        ph = 2 * math.pi * i / 8
        s = math.sin(ph)
        lift_n = max(0.0, math.sin(ph + math.pi / 2)) * 7
        lift_f = max(0.0, math.sin(ph - math.pi / 2)) * 7
        fr.append(dict(root=(2, -2 * abs(math.sin(ph + math.pi / 4))), lean=12, ankles=[(11 * s, -lift_n), (-11 * s, -lift_f)],
                       wrists=[(-8 * s, -4 - 3 * abs(s)), (6 * s, -3)]))
    c["run"] = ("run", fr, [4] * 8)
    # talk: 3 drawings: still, the near hand rises open at the chest, a small head nod (played 0,1,2,1 by the scene)
    c["talk"] = ("talk", [dict(), dict(wrists=[(6, -9), (0, 0)], head=(0, 0)), dict(wrists=[(8, -11), (0, 0)], head=(1, 1))], [8, 8, 8])
    # stance: en garde: knees bent 3 px, feet apart, the sword hand forward at the chest, a slow 1 px breath (4 drawings)
    g = dict(root=(-1, 3), lean=4, ankles=[(-6, 0), (6, 0)], wrists=[(4, -6), (10, -10)], knee_bend=(1, 1))
    c["stance"] = ("fencing guard stance", [dict(g, root=(-1, 3 + b)) for b in (0, 0, 1, 1)], [10] * 4)
    # thrust (the Duelist's row: 0-4 draw back = the tell, 5-7 the thrust, 8 back to guard): the gold thrust; the lunge's front foot 10 px
    fr = []
    for i in range(5):  # draw back: weight to the back foot, the blade comes back beside the hip
        t = ease(i / 4)
        fr.append(dict(root=(-1 - 3 * t, 3 + t), lean=4 - 6 * t, ankles=[(-6 - 1 * t, 0), (6, 0)], wrists=[(4 - 6 * t, -6 + 2 * t), (10 - 14 * t, -10 + 4 * t)]))
    for i, t in enumerate((0.6, 1.0, 1.0)):  # the lunge: the front foot out, the arm and blade straight forward at chest height
        fr.append(dict(root=(-4 + 10 * t, 4 + 1 * t), lean=-2 + 14 * t, ankles=[(-8 - 2 * t, 0), (6 + 12 * t, 0)], wrists=[(-2 + 2 * t, -4), (-4 + 26 * t, -6 - 2 * t)]))
    fr.append(dict(g))
    c["thrust"] = ("sword thrust lunge", fr, [4, 4, 4, 4, 4, 2, 3, 6, 8])
    # strike: a cut: the blade up and back over the shoulder, down across the front, follow-through low (6 drawings)
    w = [(4, -6), (10, -10)]
    keys = [((-1, 3), 4, [(2, -8), (-2, -26)]), ((-2, 2), 0, [(0, -10), (-6, -28)]), ((2, 3), 10, [(6, -6), (20, -16)]),
            ((4, 4), 14, [(8, -2), (22, 0)]), ((3, 4), 10, [(6, -2), (16, 2)]), ((-1, 3), 4, w)]
    c["strike"] = ("sword slash", [dict(root=r, lean=l, ankles=[(-6, 0), (8, 0)], wrists=ww) for r, l, ww in keys], [5, 4, 2, 3, 6, 8])
    # block: the blade held up across the front, braced back (3 drawings)
    c["block"] = ("sword block", [dict(g), dict(root=(-2, 3), lean=-4, ankles=[(-7, 0), (6, 0)], wrists=[(6, -12), (8, -22)]),
                                   dict(root=(-3, 4), lean=-6, ankles=[(-8, 0), (6, 0)], wrists=[(6, -12), (8, -23)])], [4, 6, 10])
    # hurt: thrown back, head back, arms out (3 drawings)
    c["hurt"] = ("hurt recoil", [dict(root=(-3, 1), lean=-10, head=(-1, 0), wrists=[(-4, -6), (6, -4)]),
                                 dict(root=(-4, 2), lean=-14, head=(-2, 0), wrists=[(-6, -8), (4, -6)]),
                                 dict(root=(-2, 2), lean=-6, wrists=[(-2, -2), (4, -2)])], [4, 6, 8])
    # kneel: down on the near knee, the sword planted (4 drawings, the last held as a pose)
    fr = []
    for i in range(4):
        t = ease(i / 3)
        fr.append(dict(root=(0, 12 * t), lean=8 * t, ankles=[(-8 * t, 0), (8 * t, 0)], knee_bend=(-1, 1), wrists=[(8 * t, -2 * t), (6 * t, 8 * t)]))
    c["kneel"] = ("kneel down on one knee", fr, [5, 5, 6, 30])
    # offer_hand: the near hand reaches forward open, palm up, at his height (4 drawings, the last held)
    fr = []
    for i in range(4):
        t = ease(i / 3)
        fr.append(dict(root=(t, 1 * t), lean=10 * t, wrists=[(4 + 16 * t, -6 * t), (0, 0)]))
    c["offer_hand"] = ("reach out a hand to help someone up", fr, [5, 5, 6, 30])
    # sit: down to the ground, knees up, arms on the knees (4 drawings, the last held)
    fr = []
    for i in range(4):
        t = ease(i / 3)
        fr.append(dict(root=(-4 * t, 18 * t), lean=-4 * t, ankles=[(16 * t, 0), (18 * t, 0)], knee_bend=(1, 1), wrists=[(12 * t, -8 * t), (14 * t, -8 * t)]))
    c["sit"] = ("sit down on the ground", fr, [6, 6, 8, 30])
    # step_back: two steps back, the far hand to the hilt at the hip (6 drawings, the last held)
    fr = []
    for i in range(6):
        t = ease(i / 5)
        s = math.sin(math.pi * i / 2.5)
        fr.append(dict(root=(-10 * t, 0), lean=-6 * t, ankles=[(-10 * t + 4 * s, -2 * abs(s)), (-10 * t - 4 * s, 0)], wrists=[(-2, -2 * t), (-4 * t, -4 * t)]))
    c["step_back"] = ("step back warily with a hand on the sword", fr, [5, 5, 5, 5, 6, 30])
    return c


CUT = {"run", "strike", "hurt"}  ## Run 27 lead (2 h 45 min usage stop): only what the story shows

EDGES = [("NECK", "RIGHT SHOULDER"), ("NECK", "LEFT SHOULDER"), ("RIGHT SHOULDER", "RIGHT ELBOW"), ("RIGHT ELBOW", "RIGHT ARM"),
         ("LEFT SHOULDER", "LEFT ELBOW"), ("LEFT ELBOW", "LEFT ARM"), ("NECK", "RIGHT HIP"), ("NECK", "LEFT HIP"), ("RIGHT HIP", "RIGHT KNEE"),
         ("RIGHT KNEE", "RIGHT LEG"), ("LEFT HIP", "LEFT KNEE"), ("LEFT KNEE", "LEFT LEG"), ("NECK", "NOSE")]


def animatic(poses: list[dict], path: str, s: int = 3) -> None:
    im = Image.new("RGB", (len(poses) * W * s, H * s), (24, 20, 34))
    d = ImageDraw.Draw(im)
    for i, p in enumerate(poses):
        ox = i * W * s
        d.line([(ox, (H - 4) * s), (ox + W * s, (H - 4) * s)], fill=(60, 60, 80))
        for a, b in EDGES:
            far = a.startswith("LEFT") or b.startswith("LEFT")
            d.line([(ox + p[a][0] * s, p[a][1] * s), (ox + p[b][0] * s, p[b][1] * s)], fill=(120, 110, 160) if far else (240, 220, 200), width=2)
        d.ellipse([ox + p["NOSE"][0] * s - 5, p["NOSE"][1] * s - 5, ox + p["NOSE"][0] * s + 5, p["NOSE"][1] * s + 5], outline=(240, 220, 200))
    im.save(path)


def main() -> None:
    base = json.load(open(sys.argv[1]))
    out = sys.argv[2]
    want = sys.argv[3:]
    os.makedirs(out, exist_ok=True)
    rg = Rig(base["keypoints"])
    for name, (action, frames, holds) in clips(rg).items():
        if (want and name not in want) or (not want and name in CUT):
            continue
        poses = [rg.pose(**f) for f in frames]
        json.dump({"clip": name, "action": action, "holds": holds, "keypoints": [rg.keypoints(p) for p in poses]}, open(os.path.join(out, name + ".json"), "w"))
        animatic(poses, os.path.join(out, name + "_anim.png"))
        print(name, len(poses), "frames, holds", holds)


if __name__ == "__main__":
    main()
