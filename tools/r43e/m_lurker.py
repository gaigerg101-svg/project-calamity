"""Run 43 E: the Sap Lurker's motion on the rig (rigs/lurker.json). The bulb hangs to the LEFT (source). Clips: idle 6 loop, tell 6 (40 ticks), strike 4 (the eruption, 72 px up), open 2 loop, hurt 3, death 6.
python tools/r43e/m_lurker.py [clip ...]"""
import math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import skel
from skel import Rig, pose, ease, wave

R = Rig("lurker")


def idle(n=6):
    out = []
    for i in range(n):
        t = i / n
        rot = {"s1": 2.5 * wave(t), "s2": 3 * wave(t, 0.08), "s3": 3 * wave(t, 0.16), "st": 2 * wave(t, 0.25), "bc": 6 * wave(t, 0.35), "bd": 8 * wave(t, 0.45),
               "tb": 7 * wave(t, 0.1), "tm": 11 * wave(t, 0.22), "tt": 12 * wave(t, 0.34)}
        off = {"th": (0.8 * wave(t, 0.3), 0.8 * wave(t, 0.1))}
        out.append(pose(R, rot=rot, off=off, root=(0.0, 0.5 * wave(t, 0.2))))
    return out


def tell(n=6):
    # it gathers: the stem arches back and lifts the bulb, the tendril coils tight, the whole thing swells upward
    P = [0.0, 0.18, 0.4, 0.65, 0.88, 1.0]
    out = []
    for i in range(n):
        p = ease(P[i])
        t = i / n
        rot = {"s1": 5 * p, "s2": 7 * p, "s3": 6 * p, "st": -8 * p, "bc": -10 * p, "tb": -18 * p, "tm": -26 * p, "tt": -30 * p}
        off = {"bd": (0.0, -2 * p), "bt": (0.0, -2 * p)}
        out.append(pose(R, rot=rot, off=off, root=(0.0, 1.2 * p * wave(t * 4, 0.0))))
    return out


def strike(n=4):
    # the eruption: the stem straightens and shoots up ~25 px over its rest height, the bulb flung open, thorns spread
    P = [0.45, 1.0, 1.0, 0.7]
    out = []
    for i in range(n):
        p = P[i]
        rot = {"s2": -6 * p, "s3": -12 * p, "s4": -14 * p, "st": 22 * p, "sa": 8 * p, "bc": 10 * p, "tb": 24 * p, "tm": 30 * p}
        off = {"s4": (-3 * p, -9 * p), "st": (-4 * p, -12 * p), "sa": (-4 * p, -12 * p), "th": (5 * p, -6 * p), "tt": (4 * p, -10 * p)}
        out.append(pose(R, rot=rot, off=off, root=(0.0, 0.0)))
    return out


def opn(n=2):
    out = []
    for i in range(n):
        s = float(i)
        rot = {"s2": 10, "s3": 12 + 3 * s, "s4": 16, "st": 10 + 4 * s, "bc": 14 + 3 * s, "bd": 10 * s, "tb": 8, "tm": 14 + 5 * s}
        off = {"br": (0.0, 5.0 + 1.5 * s), "bc": (0.0, 6.0 + 1.5 * s), "bd": (0.0, 6.5 + 1.5 * s), "bt": (0.0, 7.0 + 2 * s)}
        out.append(pose(R, rot=rot, off=off, root=(0.0, 1.0)))
    return out


def hurt(n=3):
    P = [(1.0), (0.6), (0.2)]
    out = []
    for i in range(n):
        k = P[i]
        rot = {"s2": -9 * k, "s3": -10 * k, "st": 12 * k, "bc": 14 * k, "tb": 16 * k, "tm": 22 * k}
        out.append(pose(R, rot=rot, root=(2.0 * k, 1.5 * k)))
    return out


def death(n=6):
    P = [0.12, 0.3, 0.52, 0.72, 0.9, 1.0]
    out = []
    for i in range(n):
        p = ease(P[i])
        rot = {"s1": 10 * p, "s2": 22 * p, "s3": 30 * p, "s4": 30 * p, "st": 30 * p, "bc": 22 * p, "tb": 40 * p, "tm": 30 * p}
        off = {"br": (0.0, 14 * p), "bc": (0.0, 16 * p), "bd": (0.0, 14 * p), "bt": (0.0, 12 * p)}
        out.append(pose(R, rot=rot, off=off, root=(0.0, 6 * p)))
    return out


CLIPS = {"idle": idle, "tell": tell, "strike": strike, "open": opn, "hurt": hurt, "death": death}

if __name__ == "__main__":
    names = sys.argv[1:] or list(CLIPS)
    root = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
    os.makedirs(os.path.join(root, "proofs/r43/e/kp"), exist_ok=True)
    for nm in names:
        ps = CLIPS[nm]()
        open(os.path.join(root, "proofs/r43/e/kp/lurker_%s.json" % nm), "w").write(skel.api(R, ps))
        skel.strip(R, ps, os.path.join(root, "proofs/r43/e/anim/lurker_%s.png" % nm), sc=3, cols=6)
