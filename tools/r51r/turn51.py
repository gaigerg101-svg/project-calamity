"""Run 51 R (T's ask, 02:40: his strings now skid + turn before a tell when POSITION ends facing away, and the hand-over grew 18 -> 30 ticks): the
turn-around in 9 ticks instead of 14. Run 50's own turn (tools/r50r/tracks50.py turn_spec: the gather to the tuck, the flip there, the same drawings
back out) sampled every 1.5 of its units instead of every 1 (8 drawings: 1.5, 3, 4.5, the tuck 6 held 2, the flip on the second tuck, 4.5, 3, 1.5).
-> assets/bosses/rimefang_r51/turn (served with R51 TRANSITIONS ON; idle_look and r51_turn_first time it by its own holds).

  python tools/r51r/turn51.py [--meter]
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
import tracks50  # noqa: E402
import twin51  # noqa: E402
import bridge51  # noqa: E402

OUT = ROOT / "assets/bosses/rimefang_r51"


def spec() -> dict:
    sp = tracks50.turn_spec()
    samples = [1.5, 3.0, 4.5, 6.0, 6.0, 4.5, 3.0, 1.5]
    holds = [1, 1, 1, 2, 1, 1, 1, 1]
    starts = [sum(holds[:i]) for i in range(len(holds))]
    n = len(holds)
    sp["segments"] = [holds[:4], holds[4:], []]
    sp["sample_shift"] = {i: samples[i] - starts[i] for i in range(n)}
    sp["keys"] = {"flip": [4]}
    sp["events"] = {"tell_end": 4, "strike_on": 4, "strike_off": n, "recover_end": n - 1}
    sp["tempo"] = {"first": [5, 4, 0], "learned": [5, 4, 0]}
    return sp


def main() -> None:
    import retime  # noqa: E402
    sp = twin51.smears_only(spec())  # the two fastest pairs (9.8 px on ones at 1.5 units a tick) get Run 50's 1-tick smear of the moving parts
    frames, info, poses = clip50.build(sp)
    m = twin51.meter(sp, info, poses)
    old, _ = bridge51.load("turn")
    hs = [round(bridge51.hd(frames[i], (0, 0), frames[i + 1], (0, 0)), 1) for i in range(len(frames) - 1)]
    print("turn (9 ticks):", m, "silhouette steps", hs, "| Run 50 (14 ticks) max", max(bridge51.hd(old[i], (0, 0), old[i + 1], (0, 0)) for i in range(len(old) - 1)))
    if "--meter" in sys.argv:
        return
    tmp = HERE / "wip_turn"
    tmp.mkdir(parents=True, exist_ok=True)
    clip50.STAGE = tmp
    clip50.write("turn", sp, frames, info, poses, [], True)
    d = json.loads((tmp / "turn.json").read_text(encoding="utf-8"))
    a = np.array(Image.open(tmp / "turn.png").convert("RGBA"))
    cw = d["cell"][0]
    Image.fromarray(bridge51.sheet([a[:, i * cw:(i + 1) * cw] for i in range(int(d["frames"]))])).save(OUT / "turn.png")
    d["spec"] = "tools/r51r/turn51.py"
    (OUT / "turn.json").write_text(json.dumps(d, separators=(",", ":")), encoding="utf-8", newline="\n")
    shutil.rmtree(tmp, ignore_errors=True)
    print("-> assets/bosses/rimefang_r51/turn")


if __name__ == "__main__":
    main()
