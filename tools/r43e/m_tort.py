"""Run 43 E: the Glacier Tortoise's motion on the rig (rigs/tort.json). Facing east. Clips: idle 6, walk 8, tell 6 (36 ticks), strike 4 (12 ticks), open 2, hurt 3, death 6.
python tools/r43e/m_tort.py [clip ...]  -> proofs/r43/e/kp/tort_<clip>.json (the API keypoints) + proofs/r43/e/anim/tort_<clip>.png (3x bones over the drawing)."""
import math, os, sys, json
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import skel
from skel import Rig, pose, ease, wave

R = Rig("tort")


def idle(n=6):
    out = []
    for i in range(n):
        t = i / n
        s = wave(t)
        out.append(pose(R, rot={"n1": 3 * wave(t, 0.0), "n2": -5 * wave(t, 0.1), "t1": 6 * wave(t, 0.25), "t2": 8 * wave(t, 0.4)},
                        off={"ch": (0, 0.8 * s), "fnf": (0.6 * s, 0)}, root=(0, -0.5 * s)))
    return out


def walk(n=8):
    out = []
    A = 30.0
    for i in range(n):
        t = i / n
        rot, off = {}, {}
        for hip, foot, ph in (("fns", "fnf", 0.0), ("hff_", "", 0), ):
            pass
        legs = [("fns", "fnf", 0.0), ("hfs", "hff", 0.0), ("ffs", "fff", 0.5), ("hns", "hnf", 0.5)]
        for hip, foot, ph in legs:
            fwd = math.sin(2 * math.pi * (t + ph))
            rot[hip] = -A * fwd
            off[foot] = (0, -3.0 * max(0.0, math.cos(2 * math.pi * (t + ph))))
        rot["n1"] = 4 * wave(t, 0.1)
        rot["n2"] = -4 * wave(t, 0.2)
        rot["t1"] = 8 * wave(t, 0.3)
        rot["t2"] = 10 * wave(t, 0.45)
        bob = -0.8 * abs(math.sin(2 * math.pi * t * 1.0))
        out.append(pose(R, rot=rot, off=off, root=(0, bob)))
    return out


def tell(n=6):
    # head pulls into the shell, body crouches, front legs brace: p = how far in
    P = [0.0, 0.25, 0.55, 0.85, 1.0, 1.0]
    out = []
    for i in range(n):
        p = ease(P[i])
        rot = {"fns": -8 * p, "ffs": -8 * p, "n1": 10 * p, "n2": -14 * p}
        off = {"n1": (-9 * p, 2.5 * p), "n2": (-3 * p, 0.5 * p)}
        out.append(pose(R, rot=rot, off=off, root=(0, 1.6 * p)))
    return out


def strike(n=4):
    # the neck shoots ~30 px: a = n1, b = n2, c = head
    P = [0.30, 1.0, 1.0, 0.92]
    out = []
    for i in range(n):
        p = P[i]
        off = {"n1": (6 * p, -1.0 * p), "n2": (11 * p, -1.5 * p), "hd": (12 * p, -0.5 * p)}
        rot = {"fns": 10 * p, "ffs": 10 * p, "n1": -6 * p, "n2": 6 * p}
        out.append(pose(R, rot=rot, off=off, root=(1.2 * p, 0.6 * (1 - p))))
    return out


def opn(n=2):
    out = []
    for i in range(n):
        s = i
        off = {"n1": (6, 0.3 * s), "n2": (10.5, 1.2 + 0.6 * s), "hd": (11 - 0.8 * s, 2.0 + 0.8 * s)}
        out.append(pose(R, rot={"n1": 2, "n2": 6 + 3 * s}, off=off, root=(0.8, 0.4 * s)))
    return out


def hurt(n=3):
    P = [(1.0, -1.5), (0.6, 0.8), (0.2, 0.0)]
    out = []
    for i in range(n):
        k, dy = P[i]
        out.append(pose(R, rot={"n1": -10 * k, "n2": 8 * k, "t1": -14 * k, "fns": 12 * k, "hns": -10 * k},
                        off={"n1": (-4 * k, 0.5), "n2": (-2 * k, 1.0)}, root=(-3 * k, dy)))
    return out


def death(n=6):
    P = [0.12, 0.35, 0.6, 0.8, 0.95, 1.0]
    out = []
    for i in range(n):
        p = ease(P[i])
        rot = {"fns": 20 * p, "ffs": 24 * p, "hns": -18 * p, "hfs": -22 * p, "n1": 22 * p, "n2": 14 * p, "t1": 14 * p, "t2": 18 * p}
        off = {"fnf": (5 * p, -1.5 * p), "fff": (6 * p, -1.5 * p), "hnf": (-4 * p, -1.0 * p), "hff": (-4 * p, -1.0 * p)}
        ps = pose(R, rot=rot, off=off, root=(-2 * p, 6 * p))
        for f in ("fnf", "fff", "hnf", "hff"):  # the soles stay on the ground line (canvas y 60 = sole 64)
            ps[f] = (ps[f][0], min(ps[f][1], 60.0))
        out.append(ps)
    return out


CLIPS = {"idle": idle, "walk": walk, "tell": tell, "strike": strike, "open": opn, "hurt": hurt, "death": death}

if __name__ == "__main__":
    names = sys.argv[1:] or list(CLIPS)
    root = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
    os.makedirs(os.path.join(root, "proofs/r43/e/kp"), exist_ok=True)
    for nm in names:
        ps = CLIPS[nm]()
        open(os.path.join(root, "proofs/r43/e/kp/tort_%s.json" % nm), "w").write(skel.api(R, ps))
        skel.strip(R, ps, os.path.join(root, "proofs/r43/e/anim/tort_%s.png" % nm), sc=3, cols=8)
