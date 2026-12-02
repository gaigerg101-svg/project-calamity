"""Run 45 lane M: the Warden's rig curves (tools/r45m/rigs/warden.py) as skeletons of the custom rig estimate_custom_skeleton built for the idle drawing (14 joints), for animate_with_skeleton_v3.
python tools/r45m/pl_warden.py  ->  proofs/r45/m/warden/pl/keypoints.json, first_frame.json, rig.json
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent / "rigs"))
import warden as wd  # noqa: E402

W = H = 64
RIG = [{"name": "base", "side": "mid", "parent": None, "estimate": None}, {"name": "base_left", "side": "near", "parent": "base", "estimate": None},
       {"name": "base_right", "side": "near", "parent": "base", "estimate": None}, {"name": "stone4", "side": "mid", "parent": "base", "estimate": None},
       {"name": "stone4_left", "side": "near", "parent": "stone4", "estimate": None}, {"name": "stone4_right", "side": "near", "parent": "stone4", "estimate": None},
       {"name": "glow_seam", "side": "mid", "parent": "stone4", "estimate": None}, {"name": "stone3", "side": "mid", "parent": "glow_seam", "estimate": None},
       {"name": "stone3_right", "side": "near", "parent": "stone3", "estimate": None}, {"name": "stone2", "side": "mid", "parent": "stone3", "estimate": None},
       {"name": "stone2_right", "side": "near", "parent": "stone2", "estimate": None}, {"name": "stone1", "side": "mid", "parent": "stone2", "estimate": None},
       {"name": "stone1_right", "side": "near", "parent": "stone1", "estimate": None}, {"name": "stone1_top", "side": "mid", "parent": "stone1", "estimate": None}]
EST = {"base": (0.4688, 0.8594, 1), "base_left": (0.1875, 0.8594, 2), "base_right": (0.7812, 0.875, 2), "stone4": (0.4688, 0.6719, 1), "stone4_left": (0.2188, 0.6719, 2),
       "stone4_right": (0.7188, 0.6719, 2), "glow_seam": (0.5312, 0.4219, 1), "stone3": (0.5, 0.5, 1), "stone3_right": (0.7188, 0.4844, 2), "stone2": (0.4688, 0.3281, 1),
       "stone2_right": (0.7188, 0.3281, 2), "stone1": (0.5312, 0.1719, 1), "stone1_right": (0.6875, 0.1719, 2), "stone1_top": (0.5156, 0.0938, 1)}
LID = ["glow_seam", "stone3", "stone3_right", "stone2", "stone2_right", "stone1", "stone1_right", "stone1_top"]
CAP = ["stone1", "stone1_right", "stone1_top"]


def pose(f: dict, boost: float) -> list[dict]:
    out = []
    for name, (fx, fy, z) in EST.items():
        x, y = fx * 64.0, fy * 64.0
        if name in LID:
            x += f["lid"]["dx"] * boost
            y += f["lid"]["dy"] * boost
        if name in CAP:
            x += f["cap"]["dx"] * boost
            y += f["cap"]["dy"] * boost
        if name == "stone1_top":
            x += f["cap"]["rot"] * 0.35 * boost  # the cap tilts: its top leans
        out.append({"label": name, "x": round(x / 64.0, 3), "y": round((y + 16.0) / 80.0, 3), "z_index": z})
    return out


def main() -> None:
    boost = 1.3
    frames = wd.TELL + wd.STRIKE + wd.RECOVER
    kps = [pose(f, boost) for f in frames]
    out = Path(wd.PROOF) / "pl"
    out.mkdir(parents=True, exist_ok=True)
    (out / "keypoints.json").write_text(json.dumps(kps, separators=(",", ":")), encoding="utf-8")
    first = [{"label": n, "x": EST[n][0], "y": round((EST[n][1] * 64.0 + 16.0) / 80.0, 4), "z_index": EST[n][2]} for n in EST]
    (out / "first_frame.json").write_text(json.dumps(first, separators=(",", ":")), encoding="utf-8")
    (out / "rig.json").write_text(json.dumps(RIG, separators=(",", ":")), encoding="utf-8")
    print(len(kps), "skeletons ->", out)


if __name__ == "__main__":
    main()
