"""Run 43 E: the Warden's Eye in motion on the rig (the closed and the open skeletons are PixelLab's own estimate of eye_idle.png / eye_tell.png, 23 joints, 128 x 96 canvas, the housing at (16,16)).
Clips: idle (the iris narrows and widens, 6 loop), tell (the cage ribs swing open, 8 drawings, eased), hot (the overheat: ribs half open, shuddering, 6 loop).
python tools/r43e/m_eye.py [clip ...] -> proofs/r43/e/kp/eye_<clip>.json + proofs/r43/e/anim/eye_<clip>.png"""
import json, math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import skel
from skel import ease, wave

W, H = 128, 96
NAMES = [("co", None, "mid"), ("it", "co", "mid"), ("im", "co", "mid"), ("ib", "co", "mid"), ("lh", "co", "near"), ("lu", "lh", "near"), ("lo", "lu", "near"), ("ll", "lo", "near"), ("lb", "ll", "near"),
         ("rh", "co", "far"), ("ru", "rh", "far"), ("ro", "ru", "far"), ("rl", "ro", "far"), ("rb", "rl", "far"), ("mt", "co", "mid"), ("mm", "mt", "mid"), ("mb", "mm", "mid"),
         ("lbt", "mt", "near"), ("lbm", "lbt", "near"), ("lbp", "lbm", "near"), ("rbt", "mt", "far"), ("rbm", "rbt", "far"), ("rbp", "rbm", "far")]
CLOSED = [(0.5, 0.5), (0.5, 0.4167), (0.5, 0.4896), (0.5, 0.5729), (0.4688, 0.2812), (0.375, 0.3333), (0.2812, 0.4792), (0.375, 0.625), (0.4688, 0.6562), (0.5312, 0.2812), (0.625, 0.3333), (0.7188, 0.4792),
          (0.625, 0.625), (0.5312, 0.6562), (0.5, 0.6667), (0.5, 0.75), (0.5, 0.8333), (0.4688, 0.6771), (0.4297, 0.75), (0.4531, 0.8021), (0.5391, 0.6771), (0.5781, 0.75), (0.5547, 0.7917)]
OPEN = [(0.5, 0.4792), (0.5, 0.3958), (0.5, 0.4792), (0.5, 0.5521), (0.4688, 0.2708), (0.3438, 0.3125), (0.2188, 0.4792), (0.3438, 0.6354), (0.4688, 0.6458), (0.5312, 0.2708), (0.6719, 0.3125), (0.7891, 0.4792),
        (0.6719, 0.6354), (0.5312, 0.6458), (0.5, 0.6667), (0.5, 0.75), (0.5, 0.8333), (0.4688, 0.6771), (0.4297, 0.75), (0.4531, 0.7917), (0.5391, 0.6771), (0.5781, 0.7396), (0.5547, 0.7917)]
C = {n[0]: (p[0] * W, p[1] * H) for n, p in zip(NAMES, CLOSED)}
O = {n[0]: (p[0] * W, p[1] * H) for n, p in zip(NAMES, OPEN)}
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))


def lerp(k, extra=None):
    ps = {n: (C[n][0] + (O[n][0] - C[n][0]) * k, C[n][1] + (O[n][1] - C[n][1]) * k) for n in C}
    for n, (dx, dy) in (extra or {}).items():
        ps[n] = (ps[n][0] + dx, ps[n][1] + dy)
    return ps


def tell(n=8):
    return [lerp(ease(i / (n - 1))) for i in range(n)]


def idle(n=6):
    out = []
    for i in range(n):
        f = i / n
        d = 3.4 * wave(f, 0.0)  # the iris narrows (-) and widens (+) about its middle: top / bottom slide out and in
        ex = {"it": (0, -d), "ib": (0, d), "lo": (0.6 * wave(f, 0.2), 0), "ro": (-0.6 * wave(f, 0.2), 0), "co": (0, 0.5 * wave(f, 0.1))}
        out.append(lerp(0.0, ex))
    return out


def hot(n=6):
    out = []
    for i in range(n):
        f = i / n
        sh = 1.2 if i % 2 == 0 else -1.2
        out.append(lerp(0.45 + 0.1 * wave(f, 0.0), {"co": (sh, 0), "lh": (sh, 0), "rh": (sh, 0), "it": (0, -2.5), "ib": (0, 2.5)}))
    return out


def rig_json():
    return [{"name": n, "parent": p, "side": s, "estimate": None} for n, p, s in NAMES]


def api(poses, nd=3):
    return json.dumps([[{"label": n[0], "x": round(ps[n[0]][0] / W, nd), "y": round(ps[n[0]][1] / H, nd)} for n in NAMES] for ps in poses], separators=(",", ":"))


def strip(poses, path, sc=3, cols=8):
    from PIL import Image, ImageDraw
    src = Image.open(os.path.join(ROOT, "proofs/r43/e/up/eye_pad.png")).convert("RGBA")
    sh = Image.new("RGBA", (min(len(poses), cols) * (W * sc // 2 + 4) + 4, ((len(poses) + cols - 1) // cols) * (H * sc // 2 + 4) + 4), (28, 36, 64, 255))
    d = ImageDraw.Draw(sh)
    s2 = sc / 2
    for i, ps in enumerate(poses):
        ox, oy = 4 + (i % cols) * (W * sc // 2 + 4), 4 + (i // cols) * (H * sc // 2 + 4)
        sh.alpha_composite(src.resize((int(W * s2), int(H * s2)), Image.NEAREST), (ox, oy))
        for n, p, s in NAMES:
            if p:
                d.line([(ox + ps[p][0] * s2, oy + ps[p][1] * s2), (ox + ps[n][0] * s2, oy + ps[n][1] * s2)], fill=(255, 214, 120, 255), width=1)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    sh.save(path)


CLIPS = {"tell": tell, "idle": idle, "hot": hot}

if __name__ == "__main__":
    for nm in sys.argv[1:] or list(CLIPS):
        ps = CLIPS[nm]()
        os.makedirs(os.path.join(ROOT, "proofs/r43/e/kp"), exist_ok=True)
        open(os.path.join(ROOT, "proofs/r43/e/kp/eye_%s.json" % nm), "w").write(api(ps))
        strip(ps, os.path.join(ROOT, "proofs/r43/e/anim/eye_%s.png" % nm))
    print(json.dumps(rig_json(), separators=(",", ":")))
    print(api([lerp(0.0)])[1:-1])
