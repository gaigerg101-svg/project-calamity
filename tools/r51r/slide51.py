"""Run 51 R (Q's audit 17b): the wall swipe's skid-rake held ONE drawing (rake1's strike at k 0.6, drawing 35) for its whole slide (~18 ticks, ~75 px
along the floor). This is that drawing's own pose on the standing rig as a small LOOP while he slides: the body shudders 1 px as the claws catch, the
head and jaw jolt, the crest bristles, the tail streams and lashes behind (12 drawings on ones, a 12-tick loop; the planted parts do not move, so the
paws stay on the floor). -> assets/bosses/rimefang_r51/slide_rake{,_red}; drawn by r50_moves.gd _wall_strike's R51 line.

  python tools/r51r/slide51.py [--meter]
"""
from __future__ import annotations

import copy
import json
import math
import shutil
import sys
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / "tools/r49r"))
sys.path.insert(0, str(ROOT / "tools/r50r"))
sys.path.insert(0, str(HERE))
import clip50  # noqa: E402
import spacing  # noqa: E402
import tracks50  # noqa: E402
import twin51  # noqa: E402
import bridge51  # noqa: E402

OUT = ROOT / "assets/bosses/rimefang_r51"
SRC = 35  # rake1 (rimefang_r50) strike at k 0.6
N = 12


def _add(p: dict, part: str, rot: float = 0.0, dy: float = 0.0) -> None:
    d = p.setdefault(part, {"rot": 0.0, "dx": 0.0, "dy": 0.0})
    d["rot"] = float(d.get("rot", 0.0)) + rot
    d["dy"] = float(d.get("dy", 0.0)) + dy


def spec() -> dict:
    rs = tracks50.rake_spec()
    poses, rigs, shifts, names = spacing.poses_of(rs, True)
    assert names[SRC] == "stand", names[SRC]
    base = poses[SRC]
    part = {}
    for j in range(N):
        a = 2 * math.pi * j / N
        p = copy.deepcopy(base)
        _add(p, "head", rot=1.5 * math.sin(a - 0.5))
        _add(p, "jaw", rot=3.0 * math.sin(2 * a))
        _add(p, "crest", rot=2.0 * math.sin(a + 0.7))
        for k, t in enumerate(["t1", "t2", "t3", "t4", "t5"]):
            _add(p, t, rot=(2.0 + 1.5 * k) * math.sin(a - 0.6 * k))
        root = p.setdefault("__root", {"rot": 0.0, "dx": 0.0, "dy": 0.0})
        root["dy"] = float(root.get("dy", 0.0)) + (-1.0 if j % 6 in (2, 3) else 0.0)  # the shudder: up 1 px for 2 ticks in every 6
        part[j] = p
    holds = [1] * N  # on ones (a part's 10 px on a 2-tick hold failed the held-jump bar)
    return {"segments": [holds], "part_poses": part, "tracks": rs.get("tracks", {}), "kind": "loop", "loop": True, "hold": [0, N - 1],
            "events": {"tell_end": 0, "strike_on": 0, "strike_off": N - 1, "recover_end": N - 1}, "tempo": {"first": [sum(holds)], "learned": [sum(holds)]},
            **({"canvas": rs["canvas"]} if "canvas" in rs else {}), **({"offsets": rs["offsets"]} if "offsets" in rs else {})}


def main() -> None:
    sp = spec()
    frames, info, poses = clip50.build(sp)
    m = twin51.meter(sp, info, poses)
    hs = [round(bridge51.hd(frames[i], (0, 0), frames[(i + 1) % N], (0, 0)), 1) for i in range(N)]
    src = bridge51.load("rake1")[0][SRC]
    print("slide_rake:", m, "silhouette steps", hs, "from rake1 d35:", round(bridge51.hd(src, (0, 0), frames[0], (0, 0)), 1))
    if "--meter" in sys.argv:
        return
    tmp = HERE / "wip_slide"
    tmp.mkdir(parents=True, exist_ok=True)
    clip50.STAGE = tmp
    clip50.write("slide_rake", sp, frames, info, poses, ["red"], True)
    for suf in ["", "_red"]:
        d = json.loads((tmp / f"slide_rake{suf}.json").read_text(encoding="utf-8"))
        a = np.array(Image.open(tmp / f"slide_rake{suf}.png").convert("RGBA"))
        cw = d["cell"][0]
        Image.fromarray(bridge51.sheet([a[:, i * cw:(i + 1) * cw] for i in range(int(d["frames"]))])).save(OUT / f"slide_rake{suf}.png")
        d["spec"] = "tools/r51r/slide51.py"
        (OUT / f"slide_rake{suf}.json").write_text(json.dumps(d, separators=(",", ":")), encoding="utf-8", newline="\n")
    shutil.rmtree(tmp, ignore_errors=True)
    print("-> assets/bosses/rimefang_r51/slide_rake{,_red}")


if __name__ == "__main__":
    main()
