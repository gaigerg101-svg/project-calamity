"""Run 55 lane A: the ram's custom skeleton (PixelLab estimate_custom_skeleton on tools/r55a/src/ram_idle_pad.png, 23:58) moved by the rig's gallop poses
(ram54.STRIKE54): each joint follows the rig part that owns its pixel in the rest pose (the nearest owned pixel when it lies on none)."""
import json
import math
import sys
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import ram55  # noqa: E402
import ram52  # noqa: E402
import ram54  # noqa: E402
import bake55  # noqa: E402

EST = json.loads((HERE / "src" / "ram_skel_est.json").read_text(encoding="utf-8"))


def fwd(parts, fr_, name, x, y):
    ix = {p["name"]: p for p in parts}
    q = name
    while q:
        p = ix[q]
        k = fr_.get(q, {})
        a = math.radians(float(k.get("rot", 0.0)))
        px, py = p["pivot"]
        c, s = math.cos(a), math.sin(a)
        x, y = px + (x - px) * c - (y - py) * s + float(k.get("dx", 0.0)), py + (x - px) * s + (y - py) * c + float(k.get("dy", 0.0))
        q = p.get("parent")
    return x, y


def main():
    rel, ground = ram55.source()
    rest = ram52.rig(rel, ground, [{}])
    res = bake55.bake(rest, None)
    own = res[0][1]
    names = [p["name"] for p in rest["parts"]]
    W, H = 128, 96
    ys, xs = np.where(own >= 0)
    first = EST["frames"][0]
    jpart = {}
    for j in first:
        x, y = int(j["x"] * W), int(j["y"] * H)
        if 0 <= x < W and 0 <= y < H and own[y, x] >= 0:
            jpart[j["label"]] = names[own[y, x]]
        else:
            k = int(np.argmin((xs - x) ** 2 + (ys - y) ** 2))
            jpart[j["label"]] = names[own[ys[k], xs[k]]]
    # the far legs and the chest by hand: the head's polygon and the near fore leg's cover their pixels in the rest pose
    jpart.update({"chest": "body", "front_far_shoulder": "body", "front_far_elbow": "fore_f", "front_far_wrist": "fore_f",
                  "hind_far_hip": "body", "hind_far_knee": "hind_f", "hind_far_ankle": "hind_f", "horn_far_tip": "head", "tail_1": "head", "tail_2": "head", "tail_3": "head", "tail_4": "head"})
    frames = ram54.STRIKE54
    rig = ram52.rig(rel, ground, frames)
    bres = bake55.bake(rig, None)
    out = []
    for fr_, (_, _, key) in zip(frames, bres):
        sh = key["body"][-1]
        sk = []
        for j in first:
            x, y = fwd(rig["parts"], fr_, jpart[j["label"]], j["x"] * W, j["y"] * H)
            sk.append({"label": j["label"], "x": round(x / W, 4), "y": round((y + sh) / H, 4), "z_index": j["z_index"]})
        out.append(sk)
    print(json.dumps(jpart))
    print(json.dumps(out, separators=(",", ":")))


if __name__ == "__main__":
    main()
