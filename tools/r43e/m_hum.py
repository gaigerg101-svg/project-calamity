"""Run 43 E: the Wasteland's soldiers on the rig: the Trooper (rifle + bayonet: idle, walk, coil, lunge, rise_coil, rise, hurt, death) and the Grenadier (idle, walk, spit, hurt, death).
Humanoid skeletons in the 18-joint COCO labels PixelLab takes (rigs/trooper.json, rigs/grenadier.json; MH and HEAD are FK-only joints). Facing east.
python tools/r43e/m_hum.py <trooper|grenadier> [clip ...]  -> proofs/r43/e/kp/<who>_<clip>.json + proofs/r43/e/anim/<who>_<clip>.png
Angles in degrees, positive = clockwise on screen: a hanging limb turned positive swings its end BACK (west); a forward leg is a negative hip angle."""
import math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import skel
from skel import Rig, pose, ease, wave, settle

KEY = {"lean": "MH", "up": "NECK", "head": "HEAD", "ra": "RIGHT SHOULDER", "rf": "RIGHT ELBOW", "la": "LEFT SHOULDER", "lf": "LEFT ELBOW",
       "rt": "RIGHT HIP", "rk": "RIGHT KNEE", "lt": "LEFT HIP", "lk": "LEFT KNEE"}
FEET = ("RIGHT LEG", "LEFT LEG")


class Who:
    def __init__(self, name):
        self.name = name
        self.R = Rig(name)
        base = pose(self.R)
        self.ground = max(base[f][1] for f in FEET)

    def p(self, dx=0.0, dy=0.0, ground=True, **kw):
        rot = {KEY[k]: v for k, v in kw.items() if k in KEY}
        ps = pose(self.R, rot=rot, root=(dx, dy))
        return settle(self.R, ps, FEET, self.ground) if ground else ps


def trooper_clips(W: Who):
    p = W.p

    def idle(n=6):
        return [p(dy=0.5 * wave(i / n), up=1.5 * wave(i / n, 0.1), head=2 * wave(i / n, 0.3), ra=2 * wave(i / n, 0.2), la=2 * wave(i / n, 0.25)) for i in range(n)]

    def walk(n=6):
        out = []
        for i in range(n):
            f = i / n
            rs, ls = math.sin(2 * math.pi * f), math.sin(2 * math.pi * (f + 0.5))
            out.append(p(dy=-1.6 * abs(rs), lean=3, rt=-36 * rs, lt=-36 * ls, rk=10 + 46 * max(0, math.cos(2 * math.pi * f)), lk=10 + 46 * max(0, math.cos(2 * math.pi * (f + 0.5))),
                         ra=3 * wave(f, 0.2), la=3 * wave(f, 0.25), head=-2 * wave(f, 0.1)))
        return out

    def coil(n=5):
        P = [0.0, 0.25, 0.55, 0.85, 1.0]
        out = []
        for i in range(n):
            k = ease(P[i])
            out.append(p(dx=-3 * k, dy=2.5 * k, lean=-8 * k, up=-4 * k, ra=-18 * k, rf=-30 * k, la=-22 * k, lf=-26 * k, rt=-14 * k, rk=26 * k, lt=18 * k, lk=22 * k))
        return out

    def lunge(n=9):
        P = [0.25, 0.9, 1.0, 1.0, 1.0, 0.92, 0.82, 0.7, 0.58]
        out = []
        for i in range(n):
            k = P[i]
            out.append(p(dx=11 * k, dy=1.5 * k, lean=14 * k, up=4 * k, ra=38 * k, rf=-52 * k, la=44 * k, lf=-46 * k, rt=-32 * k, rk=4 * k, lt=26 * k, lk=2 * k))
        return out

    def rise_coil(n=6):
        P = [0.0, 0.2, 0.45, 0.7, 0.9, 1.0]
        out = []
        for i in range(n):
            k = ease(P[i])
            out.append(p(dy=5 * k, lean=-4 * k, ra=-70 * k, rf=-30 * k, la=-76 * k, lf=-28 * k, rt=-20 * k, rk=44 * k, lt=-10 * k, lk=40 * k, up=-6 * k))
        return out

    def rise(n=4):
        out = []
        for i in range(n):
            k = wave(i / n, 0.0)
            out.append(p(dy=-6 + 1.5 * k, ground=False, lean=-2, ra=-100, rf=-8, la=-104, lf=-6, rt=-34 + 4 * k, rk=70, lt=-20 - 4 * k, lk=64, up=-4))
        return out

    def hurt(n=7):
        P = [0.7, 1.0, 0.9, 0.7, 0.45, 0.2, 0.0]
        out = []
        for i in range(n):
            k = P[i]
            out.append(p(dx=-4 * k, lean=-16 * k, up=-6 * k, head=-14 * k, ra=-30 * k, rf=-20 * k, la=-34 * k, lf=-16 * k, rt=-8 * k, rk=14 * k, lt=10 * k, lk=18 * k))
        return out

    def death(n=9):
        P = [0.1, 0.25, 0.45, 0.62, 0.78, 0.9, 0.97, 1.0, 1.0]
        out = []
        for i in range(n):
            k = ease(P[i])
            ps = p(dx=-14 * k, ground=False, lean=-84 * k, head=-14 * k, ra=-40 * k, rf=-30 * k, la=-34 * k, lf=-24 * k, rt=18 * k, rk=34 * k, lt=26 * k, lk=26 * k)
            out.append(settle(W.R, ps, FEET + ("RIGHT ARM", "LEFT ARM", "NECK", "NOSE"), W.ground + (0.0 if k < 0.85 else 0.0)))
        return out

    return {"idle": idle, "walk": walk, "coil": coil, "lunge": lunge, "rise_coil": rise_coil, "rise": rise, "hurt": hurt, "death": death}


def grenadier_clips(W: Who):
    p = W.p

    def idle(n=5):
        return [p(dy=0.6 * wave(i / n), up=1.5 * wave(i / n, 0.1), ra=4 * wave(i / n, 0.2), rf=-3 * wave(i / n, 0.3), la=3 * wave(i / n, 0.25), head=2 * wave(i / n, 0.3)) for i in range(n)]

    def walk(n=7):
        out = []
        for i in range(n):
            f = i / n
            rs, ls = math.sin(2 * math.pi * f), math.sin(2 * math.pi * (f + 0.5))
            out.append(p(dy=-1.6 * abs(rs), lean=2, rt=-36 * rs, lt=-36 * ls, rk=10 + 46 * max(0, math.cos(2 * math.pi * f)), lk=10 + 46 * max(0, math.cos(2 * math.pi * (f + 0.5))),
                         ra=-16 * ls, la=-16 * rs, rf=-10, lf=-10))
        return out

    def spit(n=9):
        # the throw: the near arm cocks back and up (wind-up, frames 0-3), whips forward and releases (4-5), follows through and recovers (6-8)
        A = [(0.0, 0.0), (-40.0, 0.5), (-130.0, 0.85), (-150.0, 1.0), (-40.0, 0.6), (50.0, 0.3), (60.0, 0.15), (40.0, 0.05), (10.0, 0.0)]
        out = []
        for i in range(n):
            ang, k = A[i]
            out.append(p(dx=2 * k if ang > 0 else -2 * k, lean=-10 * k if ang < -60 else 12 * k, up=-6 * k if ang < -60 else 4 * k, ra=ang, rf=-40 * k if ang < -60 else -8, la=-20 * k, lf=-12, rt=-12 * k, rk=10 * k, lt=14 * k, lk=8 * k))
        return out

    def hurt(n=6):
        P = [0.7, 1.0, 0.85, 0.6, 0.3, 0.0]
        return [p(dx=-4 * P[i], lean=-15 * P[i], up=-6 * P[i], head=-12 * P[i], ra=-26 * P[i], rf=-18 * P[i], la=-30 * P[i], lf=-14 * P[i], rt=-8 * P[i], rk=14 * P[i], lt=10 * P[i], lk=16 * P[i]) for i in range(n)]

    def death(n=7):
        P = [0.15, 0.35, 0.58, 0.78, 0.92, 1.0, 1.0]
        out = []
        for i in range(n):
            k = ease(P[i])
            ps = p(dx=-12 * k, ground=False, lean=-82 * k, head=-12 * k, ra=-30 * k, rf=-24 * k, la=-26 * k, lf=-20 * k, rt=14 * k, rk=30 * k, lt=22 * k, lk=24 * k)
            out.append(settle(W.R, ps, FEET + ("RIGHT ARM", "LEFT ARM", "NECK", "NOSE"), W.ground))
        return out

    return {"idle": idle, "walk": walk, "spit": spit, "hurt": hurt, "death": death}


if __name__ == "__main__":
    who = sys.argv[1]
    W = Who(who)
    C = trooper_clips(W) if who == "trooper" else grenadier_clips(W)
    names = sys.argv[2:] or list(C)
    root = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
    os.makedirs(os.path.join(root, "proofs/r43/e/kp"), exist_ok=True)
    for nm in names:
        ps = C[nm]()
        open(os.path.join(root, "proofs/r43/e/kp/%s_%s.json" % (who, nm)), "w").write(skel.api(W.R, ps, z=False))
        skel.strip(W.R, ps, os.path.join(root, "proofs/r43/e/anim/%s_%s.png" % (who, nm)), sc=3, cols=9)
