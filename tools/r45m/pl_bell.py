"""Run 45 lane M: the Bell's rig curves (tools/r45m/rigs/bell.py) as skeletons of the custom rig estimate_custom_skeleton built for the idle drawing (20 joints).
python tools/r45m/pl_bell.py  ->  proofs/r45/m/bell/pl/keypoints_c.json, first_c.json, rig.json
"""
from __future__ import annotations

import json
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent / "rigs"))
import bell as bl  # noqa: E402

RIG = json.loads('[{"name":"yoke","side":"mid","parent":null,"estimate":null},{"name":"bell_crown","side":"mid","parent":"yoke","estimate":null},{"name":"yoke_left","side":"near","parent":"yoke","estimate":null},{"name":"yoke_right","side":"far","parent":"yoke","estimate":null},{"name":"bell_waist","side":"mid","parent":"bell_crown","estimate":null},{"name":"bell_mouth_left","side":"near","parent":"bell_waist","estimate":null},{"name":"bell_mouth_right","side":"far","parent":"bell_waist","estimate":null},{"name":"bell_mouth_mid","side":"mid","parent":"bell_waist","estimate":null},{"name":"clapper_top","side":"mid","parent":"bell_mouth_mid","estimate":null},{"name":"clapper_tip","side":"mid","parent":"clapper_top","estimate":null},{"name":"frame_left_top","side":"near","parent":"yoke","estimate":null},{"name":"frame_left_mid","side":"near","parent":"frame_left_top","estimate":null},{"name":"frame_left_low","side":"near","parent":"frame_left_mid","estimate":null},{"name":"frame_left_foot","side":"near","parent":"frame_left_low","estimate":null},{"name":"frame_right_top","side":"far","parent":"yoke","estimate":null},{"name":"frame_right_mid","side":"far","parent":"frame_right_top","estimate":null},{"name":"frame_right_low","side":"far","parent":"frame_right_mid","estimate":null},{"name":"frame_right_foot","side":"far","parent":"frame_right_low","estimate":null},{"name":"frame_crossbeam_left","side":"near","parent":"frame_left_top","estimate":null},{"name":"frame_crossbeam_right","side":"far","parent":"frame_right_top","estimate":null}]')
EST = {"yoke": (0.6094, 0.2812), "bell_crown": (0.6094, 0.3438), "yoke_left": (0.5, 0.3281), "yoke_right": (0.7188, 0.3281), "bell_waist": (0.6094, 0.5), "bell_mouth_left": (0.4688, 0.7188),
       "bell_mouth_right": (0.7812, 0.7188), "bell_mouth_mid": (0.625, 0.7344), "clapper_top": (0.6094, 0.7344), "clapper_tip": (0.5938, 0.8438), "frame_left_top": (0.2656, 0.125),
       "frame_left_mid": (0.2031, 0.4688), "frame_left_low": (0.1562, 0.7188), "frame_left_foot": (0.1094, 0.9375), "frame_right_top": (0.7812, 0.125), "frame_right_mid": (0.8438, 0.4688),
       "frame_right_low": (0.8438, 0.7188), "frame_right_foot": (0.9062, 0.9375), "frame_crossbeam_left": (0.375, 0.1719), "frame_crossbeam_right": (0.75, 0.1719)}
SWING = ["bell_crown", "bell_waist", "bell_mouth_left", "bell_mouth_right", "bell_mouth_mid", "clapper_top", "clapper_tip"]
FRAME = [k for k in EST if k.startswith("frame_")]


def rot(p, c, deg):
    a = math.radians(deg)
    x, y = p[0] - c[0], p[1] - c[1]
    return (c[0] + x * math.cos(a) - y * math.sin(a), c[1] + x * math.sin(a) + y * math.cos(a))


def pose(f: dict, boost: float) -> list[dict]:
    yk = (EST["yoke"][0] * 64, EST["yoke"][1] * 64)
    r = f["bell"]["rot"] * boost
    out = []
    for name, (fx, fy) in EST.items():
        p = (fx * 64.0, fy * 64.0)
        if name in SWING:
            p = rot(p, yk, r * (1.35 if name.startswith("clapper") else 1.0))
        if name in FRAME:
            p = (p[0] + f["frame"]["dx"] * boost, p[1])
        out.append({"label": name, "x": round(min(max(p[0] / 64.0, 0.01), 0.99), 3), "y": round(min(max(p[1] / 64.0, 0.01), 0.99), 3)})
    return out


def main() -> None:
    frames = bl.TELL + bl.STRIKE + bl.SETTLE
    kps = [pose(f, 1.3) for f in frames]
    out = Path(bl.PROOF) / "pl"
    out.mkdir(parents=True, exist_ok=True)
    (out / "keypoints_c.json").write_text(json.dumps(kps, separators=(",", ":")), encoding="utf-8")
    (out / "first_c.json").write_text(json.dumps([{"label": n, "x": EST[n][0], "y": EST[n][1]} for n in EST], separators=(",", ":")), encoding="utf-8")
    (out / "rig.json").write_text(json.dumps(RIG, separators=(",", ":")), encoding="utf-8")
    print(len(kps), "skeletons ->", out)


if __name__ == "__main__":
    main()
