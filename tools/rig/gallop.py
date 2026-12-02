"""Run 20 C: the monster's bounding run (8 frames), as a rig file for rig_bake.py AND as PixelLab skeletons (same motion).

python tools/rig/gallop.py  -> assets/cutscenes/r20_pipeline/gallop_rig.json, gallop_keypoints.json
"""
from __future__ import annotations

import json
import math
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets/cutscenes/r20_pipeline"
N = 8

PARTS = [
    {"name": "front_far", "poly": [[94, 74], [106, 80], [140, 96], [140, 118], [114, 118], [94, 92]], "colours": "brown", "pivot": [98, 77], "parent": "torso", "z": 0},
    {"name": "hind_far", "poly": [[62, 84], [78, 72], [87, 76], [87, 92], [85, 116], [62, 116]], "colours": "brown", "pivot": [77, 78], "parent": "torso", "z": 1},
    {"name": "hind_shin", "poly": [[22, 92], [52, 90], [56, 98], [44, 118], [22, 118]], "colours": "pale", "pivot": [53, 95], "parent": "hind_near", "z": 2},
    {"name": "front_fore", "poly": [[86, 90], [95, 88], [118, 102], [118, 124], [92, 124], [84, 98]], "colours": "pale", "pivot": [89, 90], "parent": "front_near", "z": 6},
    {"name": "hind_near", "poly": [[24, 90], [60, 86], [76, 82], [79, 92], [62, 101], [42, 118], [24, 118]], "colours": "pale", "pivot": [73, 87], "parent": "torso", "z": 2},
    {"name": "front_near", "poly": [[80, 66], [90, 62], [93, 62], [93, 92], [118, 102], [118, 124], [92, 124], [84, 98], [78, 82]], "colours": "pale", "pivot": [88, 67], "parent": "torso", "z": 6},
    {"name": "head", "poly": [[93, 38], [136, 38], [136, 100], [93, 100]], "colours": "any", "pivot": [96, 54], "parent": "torso", "z": 5},
    {"name": "cape", "poly": [[24, 22], [78, 22], [84, 40], [80, 58], [70, 84], [58, 92], [24, 92]], "colours": "any", "pivot": [82, 52], "parent": "torso", "z": 4},
    {"name": "torso", "poly": None, "pivot": [82, 64], "parent": None, "z": 3},
]


# Run 20 C (the lead on the STEP0 sheet: "a fast crawl, not a BOUND"): a keyed bound. Contact order: the fore limbs land (a squash),
# the body passes over them, the hind legs gather UNDER the body, push off, then 4 frames with all four limbs off the ground (the body
# arcs up 10 px), the fore limbs reaching far forward for the next landing. The cape and the head trail one frame late.
#            torso rot, dy(squash), hind, front, lift
BOUND = [
    (7.0, 3.0, 6.0, -32.0, 0.0),     # 0 fore-limb landing: nose down, the body drops onto the claws (squash), hind legs trail
    (2.0, 2.0, -24.0, 6.0, 0.0),     # 1 the body passes over the planted claws, hind legs swing forward
    (-3.0, 1.0, -52.0, 24.0, 0.0),   # 2 hind legs gathered under the body, the claws leave behind it (compressed)
    (-9.0, 0.0, 8.0, -24.0, 3.0),    # 3 push-off: hind legs drive back, nose up, arms reaching
    (-7.0, 0.0, 14.0, -46.0, 8.0),   # 4 flight: stretched long
    (-1.0, 0.0, 8.0, -52.0, 10.0),   # 5 flight apex: claws far forward
    (4.0, 0.0, -6.0, -44.0, 7.0),    # 6 flight: coming down, hind legs swing in
    (7.0, 0.0, -12.0, -36.0, 2.0),   # 7 reaching down for the landing
]


def pose_i(i: int) -> dict:
    tr, dy, hind, front, lift = BOUND[i]
    pl = BOUND[(i - 1) % N][4]
    pl2 = BOUND[(i - 2) % N][4]
    v_prev = pl - pl2  # the body's rise one frame ago: the cape and hair answer it now (a frame late)
    ptr = BOUND[(i - 1) % N][0]
    return {
        "lift": lift,
        "torso": {"rot": tr, "dx": 0.0, "dy": dy},
        "hind_near": {"rot": hind}, "hind_far": {"rot": BOUND[(i - 1) % N][2] * 0.4 + hind * 0.6},
        "front_near": {"rot": front}, "front_far": {"rot": BOUND[(i - 1) % N][3] * 0.4 + front * 0.6},
        "hind_shin": {"rot": 0.75 * max(0.0, -hind)},
        "front_fore": {"rot": -0.5 * max(0.0, front)},
        "cape": {"rot": -1.6 * v_prev + 2.0},
        "head": {"rot": -0.6 * ptr - 0.8 * v_prev},
    }


def pose(t: float) -> dict:
    return pose_i(int(round(t * N)) % N)


def main() -> None:
    frames = [pose_i(i) for i in range(N)]
    rig = {"source": "assets/cutscenes/r20_pipeline/src/f721.png", "parts": PARTS, "frames": frames, "ground": 121}
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / "gallop_rig.json").write_text(json.dumps(rig, indent=1), encoding="utf-8")
    # the same motion on PixelLab's 18 joints (estimate_skeleton of f721)
    est = json.loads((OUT / "src/f721_skeleton.json").read_text(encoding="utf-8"))
    W, H = est["width"], est["height"]
    part_of = {"NOSE": "head", "RIGHT EYE": "head", "LEFT EYE": "head", "RIGHT EAR": "head", "LEFT EAR": "head", "NECK": "torso",
               "RIGHT SHOULDER": "torso", "LEFT SHOULDER": "torso", "RIGHT HIP": "torso", "LEFT HIP": "torso",
               "RIGHT ELBOW": "front_near", "RIGHT ARM": "front_fore", "LEFT ELBOW": "front_far", "LEFT ARM": "front_far",
               "RIGHT KNEE": "hind_near", "RIGHT LEG": "hind_shin", "LEFT KNEE": "hind_far", "LEFT LEG": "hind_far"}
    pix = {p["name"]: p for p in PARTS}
    out_frames = []
    for fr in frames:
        kps = []
        for k in est["keypoints"]:
            x, y = k["x"] * W, k["y"] * H
            q = part_of[k["label"]]
            while q:
                p = pix[q]
                a = math.radians(fr.get(q, {}).get("rot", 0.0))
                px, py = p["pivot"]
                c, s = math.cos(a), math.sin(a)
                x, y = px + (x - px) * c - (y - py) * s + fr.get(q, {}).get("dx", 0.0), py + (x - px) * s + (y - py) * c + fr.get(q, {}).get("dy", 0.0)
                q = p["parent"]
            kps_y_lift = fr.get("lift", 0.0)
            y -= kps_y_lift
            kps.append({"label": k["label"], "x": round((x + 16.0) / 192.0, 4), "y": round((y + 24.0) / 160.0, 4), "z_index": k["z_index"]})
        out_frames.append(kps)
    (OUT / "gallop_keypoints.json").write_text(json.dumps(out_frames), encoding="utf-8")


if __name__ == "__main__":
    main()
