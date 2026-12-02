"""Run 52 R: the gallop with REAL far legs. Run 51's gallop (tools/r51r/gallop51.py: Run 50's spec + a 1-tick smear on the fast pairs) baked on
tools/r52r/rig_leap52 (rig52.py) instead of Run 50's rig_leap50. Same spec, holds, stride, keys, events: only the far legs' pixels differ.
  python tools/r52r/gallop52.py [--meter] [--out <dir>]   -> assets/bosses/rimefang_r52/gallop{,_red}.{png,json}  (or <dir>)"""
from __future__ import annotations

import json
import shutil
import sys
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
for sub in ("tools/r49r", "tools/r50r", "tools/r51r"):
    sys.path.insert(0, str(ROOT / sub))
import clip50  # noqa: E402
import tracks50  # noqa: E402

RIG52 = HERE / "rig_leap52"
OUT = ROOT / "assets/bosses/rimefang_r52"


def use_rig52() -> None:
    """Point every Run 50/51 builder at the far-leg rig (before any pose is solved: tracks50 caches the rig and the layers' pixels by part name)."""
    tracks50.LEAP50 = RIG52
    tracks50._RIG.clear()
    tracks50._PX.clear()
    clip50.LEAP50_DIR = RIG52
    # the far paw's toes hang below its pad point: 4 correction passes left the far fore's toes 2 px under the feet line at drawing 17 (the whole drawing lifted 2 px);
    # 8 passes converge (every drawing's feet-line shift is 0)
    tracks50.plant.__defaults__ = (tracks50.GROUND + 0.5, 8)


def main() -> None:
    use_rig52()
    import retime  # noqa: E402
    import twin51  # noqa: E402
    import bridge51  # noqa: E402
    out = Path(sys.argv[sys.argv.index("--out") + 1]) if "--out" in sys.argv else OUT
    spec = tracks50.gallop_spec()
    before = clip50.build(spec)
    m0 = twin51.meter(spec, before[1], before[2])
    spec = retime.add_smears(spec)
    frames, info, poses = clip50.build(spec)
    m1 = twin51.meter(spec, info, poses)
    print("gallop on the far-leg rig:", m0, "| with smears:", m1, "smears", spec.get("smears"))
    if "--meter" in sys.argv:
        return
    out.mkdir(parents=True, exist_ok=True)
    tmp = HERE / "wip_gallop"
    tmp.mkdir(parents=True, exist_ok=True)
    clip50.STAGE = tmp
    clip50.write("gallop", spec, frames, info, poses, tracks50.SPECS["gallop"][1], True)
    for suf in ["", "_red"]:
        d = json.loads((tmp / f"gallop{suf}.json").read_text(encoding="utf-8"))
        a = np.array(Image.open(tmp / f"gallop{suf}.png").convert("RGBA"))
        cw = d["cell"][0]
        Image.fromarray(bridge51.sheet([a[:, i * cw:(i + 1) * cw] for i in range(int(d["frames"]))])).save(out / f"gallop{suf}.png")
        d["spec"] = "tools/r52r/gallop52.py"
        (out / f"gallop{suf}.json").write_text(json.dumps(d, separators=(",", ":")), encoding="utf-8", newline="\n")
    shutil.rmtree(tmp, ignore_errors=True)
    print("->", out)


if __name__ == "__main__":
    main()
