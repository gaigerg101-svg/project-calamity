"""Run 20 C: the monster's leap off the walkway's end (6 keyed poses), on gallop.py's rig: a rig bake (animatic / fallback) and the
18-joint skeletons for PixelLab's animate_with_skeleton_v3 (192x160 padded cell).

python tools/rig/leap.py -> assets/cutscenes/chase/src/leap_rig.json, leap_keypoints.json; bake: rig_bake.py leap_rig.json <dir>
"""
from __future__ import annotations

import json
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from gallop import PARTS, ROOT  # noqa: E402

OUT = ROOT / "assets/cutscenes/chase/src"


def key(trot: float, dy: float, hind: float, front: float, lift: float, cape: float, head: float) -> dict:
    return {
        "lift": lift,
        "torso": {"rot": trot, "dx": 0.0, "dy": dy},
        "hind_near": {"rot": hind}, "hind_far": {"rot": hind - 6.0},
        "front_near": {"rot": front}, "front_far": {"rot": front - 6.0},
        "hind_shin": {"rot": 0.75 * max(0.0, -hind)},
        "front_fore": {"rot": -0.5 * max(0.0, front)},
        "cape": {"rot": cape}, "head": {"rot": head},
    }


FRAMES = [
    key(4.0, 3.0, -50.0, 20.0, 0.0, 2.0, -3.0),     # gather: crouched, hind legs under it, arms folded back
    key(-10.0, 0.0, 8.0, -30.0, 6.0, -4.0, 6.0),     # push: hind legs drive back, nose up, arms reach
    key(-14.0, 0.0, 12.0, -50.0, 14.0, -9.0, 8.0),   # launch: stretched long, claws far forward, the cape still down (lags)
    key(-4.0, 0.0, 6.0, -48.0, 18.0, 6.0, 3.0),      # apex: level, the cape lifts behind it
    key(12.0, 0.0, -10.0, -30.0, 14.0, 10.0, -6.0),  # tip: nose goes down past the end of the walkway
    key(24.0, 0.0, -20.0, -15.0, 8.0, 12.0, -12.0),  # dive: head first into the void
]


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    rig = {"source": "assets/cutscenes/r20_pipeline/src/f721.png", "parts": PARTS, "frames": FRAMES}
    (OUT / "leap_rig.json").write_text(json.dumps(rig, indent=1), encoding="utf-8")
    est = json.loads((ROOT / "assets/cutscenes/r20_pipeline/src/f721_skeleton.json").read_text(encoding="utf-8"))
    part_of = {"NOSE": "head", "RIGHT EYE": "head", "LEFT EYE": "head", "RIGHT EAR": "head", "LEFT EAR": "head", "NECK": "torso",
               "RIGHT SHOULDER": "torso", "LEFT SHOULDER": "torso", "RIGHT HIP": "torso", "LEFT HIP": "torso",
               "RIGHT ELBOW": "front_near", "RIGHT ARM": "front_fore", "LEFT ELBOW": "front_far", "LEFT ARM": "front_far",
               "RIGHT KNEE": "hind_near", "RIGHT LEG": "hind_shin", "LEFT KNEE": "hind_far", "LEFT LEG": "hind_far"}
    pix = {p["name"]: p for p in PARTS}

    def kp(fr: dict) -> list:
        out = []
        for k in est["keypoints"]:
            x, y = k["x"] * 160.0, k["y"] * 128.0
            q = part_of[k["label"]]
            while q:
                p = pix[q]
                a = math.radians(fr.get(q, {}).get("rot", 0.0))
                px, py = p["pivot"]
                c, s = math.cos(a), math.sin(a)
                x, y = px + (x - px) * c - (y - py) * s + fr.get(q, {}).get("dx", 0.0), py + (x - px) * s + (y - py) * c + fr.get(q, {}).get("dy", 0.0)
                q = p["parent"]
            y -= fr.get("lift", 0.0)
            out.append({"label": k["label"], "x": round((x + 16.0) / 192.0, 4), "y": round((y + 8.0 + 16.0) / 160.0, 4), "z_index": k["z_index"]})
        return out

    first = [{"label": k["label"], "x": round((k["x"] * 160 + 16) / 192, 4), "y": round((k["y"] * 128 + 24) / 160, 4), "z_index": k["z_index"]} for k in est["keypoints"]]
    (OUT / "leap_keypoints.json").write_text(json.dumps({"first": first, "frames": [kp(f) for f in FRAMES]}), encoding="utf-8")


if __name__ == "__main__":
    main()
