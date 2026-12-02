"""Run 51 R: the gallop's on-ones jump (Run 50 meter: 11.3 px between two 1-tick drawings, bar 9): the same Run 50 gallop (tools/r50r/tracks50.py
gallop_spec, every drawing on ones, driven by distance in game) with a 1-tick smear on every pair whose fastest part still moves more than 9 px a tick
(retime.add_smears: the moving parts at the previous drawing's pose, dithered pale, BEHIND the drawing). Nothing else changes: the same drawings,
holds, stride_px, keys. -> assets/bosses/rimefang_r51/gallop{,_red}.

  python tools/r51r/gallop51.py [--meter]
"""
from __future__ import annotations

import json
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
import retime  # noqa: E402
import tracks50  # noqa: E402
import twin51  # noqa: E402
import bridge51  # noqa: E402

OUT = ROOT / "assets/bosses/rimefang_r51"


def main() -> None:
    spec = tracks50.gallop_spec()
    before = clip50.build(spec)
    m0 = twin51.meter(spec, before[1], before[2])
    spec = retime.add_smears(spec)
    frames, info, poses = clip50.build(spec)
    m1 = twin51.meter(spec, info, poses)
    print("gallop Run 50:", m0, "| Run 51 (smears on the fast pairs):", m1, "smears", spec.get("smears"))
    if "--meter" in sys.argv:
        return
    tmp = HERE / "wip_gallop"
    tmp.mkdir(parents=True, exist_ok=True)
    clip50.STAGE = tmp
    clip50.write("gallop", spec, frames, info, poses, tracks50.SPECS["gallop"][1], True)
    for suf in ["", "_red"]:
        d = json.loads((tmp / f"gallop{suf}.json").read_text(encoding="utf-8"))
        a = np.array(Image.open(tmp / f"gallop{suf}.png").convert("RGBA"))
        cw = d["cell"][0]
        Image.fromarray(bridge51.sheet([a[:, i * cw:(i + 1) * cw] for i in range(int(d["frames"]))])).save(OUT / f"gallop{suf}.png")
        d["spec"] = "tools/r51r/gallop51.py"
        (OUT / f"gallop{suf}.json").write_text(json.dumps(d, separators=(",", ":")), encoding="utf-8", newline="\n")
    shutil.rmtree(tmp, ignore_errors=True)
    print("-> assets/bosses/rimefang_r51/gallop{,_red}")


if __name__ == "__main__":
    main()
