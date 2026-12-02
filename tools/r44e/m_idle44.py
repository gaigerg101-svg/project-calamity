"""Run 44 E (leftover clips): the soldiers' idles redone as DIRECTED takes on Run 43's rigs (tools/r43e/rigs/trooper.json, grenadier.json): Run 43's written idles barely moved.
A sentry's idle, 6 drawings, a loop: the knees give and the chest settles (2 px of breath), the rifle / the flask hand sways a beat behind the chest, the head looks off and back.
python tools/r44e/m_idle44.py [trooper|grenadier] -> proofs/r44/e/kp/<who>_idle44.json (+ <who>_first.json) and proofs/r44/e/anim/<who>_idle44.png (3x animatic)"""
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "r43e"))
import skel  # noqa: E402
from m_hum import Who  # noqa: E402


def wave(t: float, ph: float = 0.0) -> float:
    return math.sin(2.0 * math.pi * (t + ph))


def idle(W: Who, n: int = 6, sway: float = 6.0, look: float = 6.0):
    out = []
    for i in range(n):
        f = i / n
        b = 0.5 + 0.5 * wave(f)  # 0..1 the breath: 1 = the knees given, the chest low
        rot = {"RIGHT HIP": -5 * b, "RIGHT KNEE": 9 * b, "LEFT HIP": -4 * b, "LEFT KNEE": 8 * b, "MH": 1.5 * b, "NECK": 3.0 * wave(f, 0.1), "HEAD": look * wave(f, 0.3),
               "RIGHT SHOULDER": -sway * wave(f, 0.15), "RIGHT ELBOW": 0.6 * sway * wave(f, 0.25), "LEFT SHOULDER": -0.7 * sway * wave(f, 0.2), "LEFT ELBOW": 0.5 * sway * wave(f, 0.3)}
        ps = skel.pose(W.R, rot=rot, off={"NECK": (0.0, 2.0 * b)})  # the chest settles 2 px on the breath out (the neck's subtree: shoulders, arms, head)
        out.append(skel.settle(W.R, ps, ("RIGHT LEG", "LEFT LEG"), W.ground))
    return out


if __name__ == "__main__":
    root = os.path.abspath(os.path.join(HERE, "..", ".."))
    kp = os.path.join(root, "proofs", "r44", "e", "kp")
    an = os.path.join(root, "proofs", "r44", "e", "anim")
    os.makedirs(kp, exist_ok=True)
    os.makedirs(an, exist_ok=True)
    for who in (sys.argv[1:] or ["trooper", "grenadier"]):
        W = Who(who)
        ps = idle(W, sway=6.0 if who == "trooper" else 9.0)
        open(os.path.join(kp, "%s_idle44.json" % who), "w").write(skel.api(W.R, ps))
        open(os.path.join(kp, "%s_first.json" % who), "w").write("[" + skel.first(W.R) + "]")
        skel.strip(W.R, ps, os.path.join(an, "%s_idle44.png" % who), sc=3, cols=6)
        neck = [round(skel.pose(W.R)["NECK"][1] - p["NECK"][1], 1) for p in ps]
        print(who, "neck rise px", neck)
