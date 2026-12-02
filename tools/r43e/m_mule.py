"""Run 43 E: the drawn Mule's motion on the rig (rigs/mule.json, 19 joints). Facing east. Clips: idle 6 loop, walk 6 loop, rear 12 (the Slam: tell 44 ticks = the forequarters rise, then the drop), hurt 3.
python tools/r43e/m_mule.py [clip ...]"""
import math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import skel
from skel import Rig, pose, ease, wave, settle

R = Rig("mule")
FEET = ("hnf", "hff", "fnf", "fff")
GROUND = max(pose(R)[f][1] for f in FEET)


def P(dy=0.0, dx=0.0, ground=True, **kw):
    ps = pose(R, rot=kw, root=(dx, dy))
    return settle(R, ps, FEET, GROUND) if ground else ps


def idle(n=6):
    return [P(dy=0.6 * wave(i / n), ch=1.2 * wave(i / n, 0.1), nk=3 * wave(i / n, 0.2), hd=4 * wave(i / n, 0.35), t1=8 * wave(i / n, 0.3), t3=12 * wave(i / n, 0.45)) for i in range(n)]


def walk(n=6):
    out = []
    A = 36.0
    for i in range(n):
        f = i / n
        kw = {}
        for hip, kn, ph in (("hnh", "hnk", 0.5), ("hfh", "hfk", 0.0), ("fnh", "fnk", 0.0), ("ffh", "ffk", 0.5)):
            s = math.sin(2 * math.pi * (f + ph))
            kw[hip] = -A * s
            kw[kn] = 8 + 40 * max(0.0, math.cos(2 * math.pi * (f + ph)))
        kw.update(nk=4 * wave(f, 0.1), hd=-4 * wave(f, 0.2), t1=8 * wave(f, 0.3), t3=12 * wave(f, 0.45))
        out.append(P(dy=-1.0 * abs(math.sin(2 * math.pi * f)), **kw))
    return out


def rear(n=9):
    # 9 drawings @ 9 fps = 60 ticks: 0-5 the forequarters rise on the hind legs (the tell, 44 ticks = drawing 6.6), 6-7 the drop and the impact (the slam), 8 settles
    K = [0.0, 0.18, 0.4, 0.65, 0.88, 1.0, 0.35, -0.1, 0.0]
    out = []
    for i in range(n):
        k = K[i]
        up = max(k, 0.0)
        kw = {"pv": -34 * k, "hnh": 34 * k, "hfh": 34 * k, "nk": -10 * up, "hd": -14 * up, "fnh": 30 * up, "ffh": 34 * up, "fnk": -62 * up, "ffk": -58 * up, "t1": -12 * up}
        if k < 0:
            kw = {"pv": 6 * -k, "hnh": -6 * -k, "hfh": -6 * -k, "nk": 8 * -k, "hd": 10 * -k, "fnk": 4 * -k, "ffk": 4 * -k}
        out.append(P(dy=2.0 if k < 0 else 0.0, **kw))
    return out


def hurt(n=3):
    K = [1.0, 0.6, 0.2]
    return [P(dx=-3 * K[i], pv=4 * K[i], nk=-12 * K[i], hd=-16 * K[i], hnh=-4 * K[i], fnh=6 * K[i], t1=-18 * K[i]) for i in range(n)]


CLIPS = {"idle": idle, "walk": walk, "rear": rear, "hurt": hurt}

if __name__ == "__main__":
    names = sys.argv[1:] or list(CLIPS)
    root = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
    os.makedirs(os.path.join(root, "proofs/r43/e/kp"), exist_ok=True)
    for nm in names:
        ps = CLIPS[nm]()
        open(os.path.join(root, "proofs/r43/e/kp/mule_%s.json" % nm), "w").write(skel.api(R, ps))
        skel.strip(R, ps, os.path.join(root, "proofs/r43/e/anim/mule_%s.png" % nm), sc=3, cols=6)
