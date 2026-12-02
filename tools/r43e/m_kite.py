"""Run 43 E: the Flare Kite's motion on the rig (rigs/kite.json). Facing east (ribbon trails left). Clips: idle 6 loop, fly 6 loop, tell 6 (36 ticks), strike 4, hurt 3, death 6.
python tools/r43e/m_kite.py [clip ...]"""
import math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import skel
from skel import Rig, pose, ease, wave

R = Rig("kite")
TAIL = ["t2", "t4", "t6", "tt"]


def flutter(t, amp=1.0, tail_amp=2.5, lan=8.0, bob=1.2):
    """one loop of wind: sail breathes, the ribbon carries a travelling wave, the lantern lags the sail."""
    rot = {"su": 4 * amp * wave(t, 0.0), "sx": 3 * amp * wave(t, 0.15), "sb": 2 * amp * wave(t, 0.5), "c1": lan * wave(t, 0.30), "ln": lan * 0.5 * wave(t, 0.42)}
    off = {"sr": (1.2 * amp * wave(t, 0.2), 1.0 * amp * wave(t, 0.1)), "sl": (0.8 * amp * wave(t, 0.35), 1.2 * amp * wave(t, 0.25))}
    for k, j in enumerate(TAIL):
        off[j] = (0.6 * wave(t, 0.1 * k), tail_amp * wave(t, 0.12 * k + 0.05))
    return pose(R, rot=rot, off=off, root=(0.0, bob * wave(t, 0.25)))


def idle(n=6):
    return [flutter(i / n) for i in range(n)]


def fly(n=6):
    return [flutter(i / n, amp=1.7, tail_amp=3.4, lan=11.0, bob=2.0) for i in range(n)]


def tell(n=6):
    # gathers: sail tips back, ribbon lifts, the lantern is pushed down and held steady
    P = [0.0, 0.2, 0.5, 0.8, 1.0, 1.0]
    out = []
    for i in range(n):
        p = ease(P[i])
        t = i / n
        rot = {"sb": -9 * p, "su": -3 * p, "c1": -4 * p + 1.5 * wave(t, 0.1) * (1 - p)}
        off = {"ln": (0.0, 2.2 * p), "lb": (0.0, 0.5 * p)}
        for k, j in enumerate(TAIL):
            off[j] = (0.0, -(3.5 + 1.8 * k) * p + 1.0 * wave(t, 0.12 * k) * (1 - p))
        out.append(pose(R, rot=rot, off=off, root=(0.0, -1.2 * p)))
    return out


def strike(n=4):
    P = [0.4, 1.0, 0.8, 0.3]
    out = []
    for i in range(n):
        p = P[i]
        rot = {"sb": 12 * p, "su": 5 * p, "c1": 12 * p, "ln": 8 * p}
        off = {"ln": (1.5 * p, 2.5 * p), "lb": (2.0 * p, 1.0 * p), "sl": (2.0 * p, -1.0 * p)}
        for k, j in enumerate(TAIL):
            off[j] = (0.0, (1.5 + 1.5 * k) * p)
        out.append(pose(R, rot=rot, off=off, root=(1.5 * p, 3.0 * p)))
    return out


def hurt(n=3):
    P = [(1.0, -14.0), (0.7, 8.0), (0.25, -3.0)]
    out = []
    for i in range(n):
        k, ang = P[i]
        rot = {"sb": ang * k, "su": -6 * k, "c1": -ang * 1.3 * k, "ln": ang * k}
        off = {j: (-1.5 * k * (idx + 1), 2.5 * k * ((idx % 2) * 2 - 1)) for idx, j in enumerate(TAIL)}
        out.append(pose(R, rot=rot, off=off, root=(-3 * k, 1.5 * k)))
    return out


def death(n=6):
    P = [0.12, 0.3, 0.55, 0.75, 0.9, 1.0]
    out = []
    for i in range(n):
        p = ease(P[i])
        # the sail folds onto the spar, the spar tips and drops, the lantern falls on its chain, the ribbon goes limp (kept inside the canvas)
        rot = {"sb": 22 * p, "su": 34 * p, "sx": 26 * p, "c1": -8 * p}
        off = {"st": (5 * p, 7 * p), "sr": (-3 * p, 4 * p), "sl": (-4 * p, 2 * p), "ln": (1 * p, 3 * p), "lb": (1 * p, 2 * p)}
        for k, j in enumerate(TAIL):
            off[j] = (1.5 * p * (k + 1), (2.0 + 1.0 * k) * p)
        ps = pose(R, rot=rot, off=off, root=(0.5 * p, 4 * p * p))
        for j in ps:  # the whole kite stays inside the 72 px canvas
            ps[j] = (ps[j][0], min(ps[j][1], 67.0))
        out.append(ps)
    return out


def flap(t, amp=1.0):
    """take B (the lead, 21 Nov: 'the sail is one rigid triangle: its trailing edge should belly and flap, the canvas bowing 2-4 px between frames, the top spar tipping a few degrees'):
    the spar tips +-4 deg, the trailing edge (sr, sk, sl) is its own chain with a travelling wave 3-4 px, the belly (sx) pushes in and out 2 px; the ribbon and the lantern lag as before."""
    rot = {"sb": 4 * amp * wave(t, 0.0), "su": 5 * amp * wave(t, 0.10), "c1": 10 * wave(t, 0.30), "ln": 5 * wave(t, 0.42)}
    off = {"sx": (2.0 * amp * wave(t, 0.30), 0.0), "sr": (3.0 * amp * wave(t, 0.00), 1.5 * amp * wave(t, 0.25)),
           "sk": (3.5 * amp * wave(t, 0.12), 2.0 * amp * wave(t, 0.37)), "sl": (3.0 * amp * wave(t, 0.24), 2.5 * amp * wave(t, 0.49))}
    for k, j in enumerate(TAIL):
        off[j] = (0.6 * wave(t, 0.1 * k), 3.0 * wave(t, 0.12 * k + 0.05))
    return pose(R, rot=rot, off=off, root=(0.0, 1.5 * wave(t, 0.25)))


def fly_b(n=6):
    return [flap(i / n) for i in range(n)]


def idle_b(n=6):
    return [flap(i / n, 0.6) for i in range(n)]


CLIPS = {"fly_b": fly_b, "idle_b": idle_b, "idle": idle, "fly": fly, "tell": tell, "strike": strike, "hurt": hurt, "death": death}

if __name__ == "__main__":
    names = sys.argv[1:] or list(CLIPS)
    root = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
    os.makedirs(os.path.join(root, "proofs/r43/e/kp"), exist_ok=True)
    for nm in names:
        ps = CLIPS[nm]()
        open(os.path.join(root, "proofs/r43/e/kp/kite_%s.json" % nm), "w").write(skel.api(R, ps))
        skel.strip(R, ps, os.path.join(root, "proofs/r43/e/anim/kite_%s.png" % nm), sc=3, cols=6)
