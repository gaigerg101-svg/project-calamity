"""Run 45 lane M: the Pilgrim's rig curves (tools/r45m/rigs/pilgrim.py TELL / STRIKE / RECOVER) turned into 18-joint skeletons for PixelLab animate_with_skeleton_v3.
python tools/r45m/pl_pilgrim.py [--boost 1.4]  ->  proofs/r45/m/pilgrim/pl/keypoints.json (compact, one list of 14 skeletons) + first_frame.json
The first-frame skeleton is the estimate_skeleton result for the padded idle drawing (112 x 64, the figure 16 px in from the left, facing east).
"""
from __future__ import annotations

import json
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent / "rigs"))
import pilgrim as pg  # noqa: E402

W, H = 112, 64
EST = {  # estimate_skeleton on upload:60579e8c-... (x, y as fractions)
    "NOSE": (0.5129, 0.2765), "NECK": (0.4306, 0.3427), "RIGHT SHOULDER": (0.3617, 0.3177), "RIGHT ELBOW": (0.2877, 0.3618), "RIGHT ARM": (0.3113, 0.2295),
    "LEFT SHOULDER": (0.4995, 0.3677), "LEFT ELBOW": (0.5163, 0.4618), "LEFT ARM": (0.5347, 0.5), "RIGHT HIP": (0.3802, 0.6206), "RIGHT KNEE": (0.3634, 0.7676),
    "RIGHT LEG": (0.318, 0.8617), "LEFT HIP": (0.4608, 0.6294), "LEFT KNEE": (0.4692, 0.7676), "LEFT LEG": (0.4507, 0.8734), "RIGHT EYE": (0.4843, 0.2412),
    "LEFT EYE": (0.5247, 0.2383), "RIGHT EAR": (0.4306, 0.203), "LEFT EAR": (0.5045, 0.2001),
}
ORDER = list(EST.keys())
HEAD = ["NOSE", "RIGHT EYE", "LEFT EYE", "RIGHT EAR", "LEFT EAR"]
FEET_PIVOT = (30 + pg.OFF[0], 60.0)
SLAB_PIVOT = (42 + pg.OFF[0], 60.0)
GRIP0 = (41.0 + pg.OFF[0], 38.0)  # where his hand holds the slab's edge, idle


def rot(p: tuple[float, float], c: tuple[float, float], deg: float) -> tuple[float, float]:
    a = math.radians(deg)
    x, y = p[0] - c[0], p[1] - c[1]
    return (c[0] + x * math.cos(a) - y * math.sin(a), c[1] + x * math.sin(a) + y * math.cos(a))


def pose(f: dict, boost: float) -> list[dict]:
    brot, bdx = f["body"]["rot"] * boost, f["body"]["dx"] * boost
    s = f["slab"]
    pts: dict[str, tuple[float, float]] = {}
    for lab, (fx, fy) in EST.items():
        p = (fx * W, fy * H)
        q = rot(p, FEET_PIVOT, brot)
        pts[lab] = (q[0] + bdx, q[1])
    for lab in HEAD:  # the head tips on top of the body's lean
        pts[lab] = rot(pts[lab], pts["NECK"], f["head"]["rot"] * boost)
    g = rot(GRIP0, SLAB_PIVOT, s["rot"] * boost)
    g = (g[0] + s["dx"] * boost, g[1] + s["dy"] * boost)
    g = rot(g, FEET_PIVOT, brot)
    g = (g[0] + bdx, g[1])
    pts["LEFT ARM"] = g
    sh = pts["LEFT SHOULDER"]
    pts["LEFT ELBOW"] = ((sh[0] + g[0]) / 2.0, (sh[1] + g[1]) / 2.0 + 3.0)
    for lab, k in (("LEFT LEG", 1.4), ("RIGHT LEG", 0.6)):  # the feet stay on the ground, they step with the lunge
        x0, y0 = EST[lab][0] * W, EST[lab][1] * H
        pts[lab] = (x0 + bdx * k, y0)
    for hip, knee, leg in (("LEFT HIP", "LEFT KNEE", "LEFT LEG"), ("RIGHT HIP", "RIGHT KNEE", "RIGHT LEG")):
        pts[knee] = ((pts[hip][0] + pts[leg][0]) / 2.0 + (EST[knee][0] - (EST[hip][0] + EST[leg][0]) / 2.0) * W, (pts[hip][1] + pts[leg][1]) / 2.0)
    return [{"label": lab, "x": round(min(max(pts[lab][0] / W, 0.01), 0.99), 3), "y": round(min(max(pts[lab][1] / H, 0.01), 0.99), 3)} for lab in ORDER]


def main() -> None:
    boost = float(sys.argv[sys.argv.index("--boost") + 1]) if "--boost" in sys.argv else 1.4
    frames = pg.TELL + pg.STRIKE + pg.RECOVER
    kps = [pose(f, boost) for f in frames]
    out = Path(pg.PROOF) / "pl"
    out.mkdir(parents=True, exist_ok=True)
    (out / "keypoints.json").write_text(json.dumps(kps, separators=(",", ":")), encoding="utf-8")
    first = [{"label": lab, "x": EST[lab][0], "y": EST[lab][1]} for lab in ORDER]
    (out / "first_frame.json").write_text(json.dumps(first, separators=(",", ":")), encoding="utf-8")
    print(len(kps), "skeletons, boost", boost, "->", out)


if __name__ == "__main__":
    main()
