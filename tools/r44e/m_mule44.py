"""Run 44 E (leftover clip): the Mule's REAR redone on Run 43's rig (tools/r43e/rigs/mule.json): Run 43's rear lifted the forequarters only ~8 px.
The act (pixelfx: a wind-up the opposite way to the blow, fast in, a held peak, contact, rebound), 9 drawings in the OxCarrier layout (tell = drawings 0-4 over 44 ticks,
the slam = 5-8 over its 8 active ticks):
  0 the dip: weight back onto the haunches, head low (the anticipation), 1-3 the forequarters climb (ease out), 4 the peak (reared ~2x Run 43, forelegs pawing, head tossed),
  5 the drop (forelegs driving down), 6-7 the impact (chest low, forelegs splayed, head down), 8 the rebound toward the stance.
python tools/r44e/m_mule44.py [a|b]  -> proofs/r44/e/kp/mule_rear_<v>.json (+ first.json, rig.json) and proofs/r44/e/anim/mule_rear_<v>.png (3x animatic)"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "r43e"))
import skel  # noqa: E402
from skel import Rig, pose, settle  # noqa: E402

R = Rig("mule")
FEET = ("hnf", "hff", "fnf", "fff")
HIND = ("hnf", "hff")
GROUND = max(pose(R)[f][1] for f in FEET)


def P(feet=FEET, dy=0.0, **kw):
    return settle(R, pose(R, rot=kw, root=(0.0, dy)), feet, GROUND)


def rear(amp=52.0, paw=1.0):
    # k: 0 = stance, 1 = the peak; negative = below the stance (the dip, the impact)
    out = []
    # 0 the dip (anticipation): haunches sink, the chest drops a little, head low
    out.append(P(pv=6, hnh=-10, hfh=-10, hnk=14, hfk=14, nk=10, hd=10, t1=6))
    for k, pw in ((0.35, 0.3), (0.72, 0.8), (0.94, 1.0), (1.0, -0.6)):
        a = amp * k
        out.append(P(feet=HIND, pv=-a, hnh=a - 4, hfh=a - 4, hnk=6 * k, hfk=6 * k, nk=-14 * k, hd=-16 * k - 4 * max(0.0, pw),
                     fnh=34 * k + 14 * pw * paw, fnk=-66 * k + 10 * pw * paw, ffh=40 * k - 12 * pw * paw, ffk=-60 * k - 8 * pw * paw, t1=-18 * k, t3=-10 * k))
    # 5 the drop: the body comes down fast, forelegs straight and driving at the floor
    out.append(P(feet=HIND, pv=-amp * 0.32, hnh=amp * 0.32, hfh=amp * 0.32, nk=6, hd=10, fnh=-10, fnk=4, ffh=-6, ffk=2, t1=-10))
    # 6-7 the impact: chest low, forelegs splayed, head down (6 the contact, 7 the weight settling lower)
    out.append(P(pv=8, hnh=-8, hfh=-8, nk=14, hd=18, fnh=-18, fnk=10, ffh=16, ffk=-6, t1=8, t3=6))
    out.append(P(pv=10, hnh=-10, hfh=-10, hnk=6, hfk=6, nk=18, hd=22, fnh=-20, fnk=12, ffh=18, ffk=-8, t1=4, t3=10))
    # 8 the rebound toward the stance
    out.append(P(pv=3, hnh=-3, hfh=-3, nk=6, hd=8, fnh=-6, fnk=4, ffh=6, ffk=-2, t1=-4))
    return out


VARIANTS = {"a": dict(amp=52.0, paw=1.0), "b": dict(amp=44.0, paw=0.4)}

if __name__ == "__main__":
    root = os.path.abspath(os.path.join(HERE, "..", ".."))
    kp = os.path.join(root, "proofs", "r44", "e", "kp")
    an = os.path.join(root, "proofs", "r44", "e", "anim")
    os.makedirs(kp, exist_ok=True)
    os.makedirs(an, exist_ok=True)
    open(os.path.join(kp, "mule_first.json"), "w").write("[" + skel.first(R) + "]")
    import json
    open(os.path.join(kp, "mule_rig.json"), "w").write(json.dumps(R.rig_json(), separators=(",", ":")))
    for v in (sys.argv[1:] or list(VARIANTS)):
        ps = rear(**VARIANTS[v])
        open(os.path.join(kp, "mule_rear_%s.json" % v), "w").write(skel.api(R, ps))
        skel.strip(R, ps, os.path.join(an, "mule_rear_%s.png" % v), sc=3, cols=9)
        chest = [round(pose(R)["ch"][1] - p["ch"][1], 1) for p in ps]
        head = [round(pose(R)["hd"][1] - p["hd"][1], 1) for p in ps]
        print(v, "chest lift px", chest, "head lift px", head)
