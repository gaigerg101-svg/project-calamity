"""Run 51 R (leftover: the ball's spin on ones, now possible past 64 drawings): Run 49's roll (rimefang_r49/roll: its curl-in and uncurl drawings kept as
they are) with the SPIN baked one drawing a tick on the ball rig (tools/r49r/rig_ball, make_ball.spin_pose's motion at every tick of its 52: the hub turns
6.9 degrees a tick instead of 16-21 every 2-3 ticks), the per-part lag (spikes, tail, head) at the same phase, each drawing's lowest pixel on the feet line.
78 drawings on two rows. -> assets/bosses/rimefang_r51/roll{,_red,_gold} (its "hold" range = the spin: R46Look.loop_frame loops it).

  python tools/r51r/roll51.py [--meter]
"""
from __future__ import annotations

import json
import math
import subprocess
import sys
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / "tools/r49r"))
sys.path.insert(0, str(ROOT / "tools/r50r"))
sys.path.insert(0, str(HERE))
import clip49  # noqa: E402
import clip50  # noqa: E402
import make_ball as MB  # noqa: E402
import tracks50  # noqa: E402
import bridge51  # noqa: E402

OUT = ROOT / "assets/bosses/rimefang_r51"
SPIN_T = sum(MB.SPIN_HOLDS)  # 52


def spin_at(t: float) -> dict:
    th = 360.0 * t / SPIN_T
    r = math.radians(th)
    return {"hub": {"rot": th}, "spikes": {"rot": 3.0 * math.sin(2 * r + 0.6)}, "tail": {"rot": 12.0 * math.sin(r + 1.3)}, "head": {"rot": 6.0 * math.sin(r + 2.4)},
            "__root": {"dx": 0, "dy": 0, "pivot": [133.6, 93.0]}}


def main() -> None:
    old, d = bridge51.load("roll")  # Run 49's (rimefang_r49)
    ev = d["events"]
    te, so = int(ev["tell_end"]), int(ev["strike_off"])
    # R3: one sheet row (64 drawings): the spin gets 64 - the curl and uncurl drawings (48), its 52 ticks spread evenly (a hold of 2 every 12th)
    ns = 64 - te - (len(old) - so)
    sh = [1] * ns
    for k in range(SPIN_T - ns):
        sh[(k * ns) // max(1, SPIN_T - ns) + ns // (2 * max(1, SPIN_T - ns))] += 1
    starts = [sum(sh[:i]) for i in range(ns)]
    poses = [tracks50._ball_grounded(spin_at(float(t))) for t in starts]
    sp = {"segments": [sh], "rig_of": {i: "ball" for i in range(ns)}, "second_poses": dict(enumerate(poses)),
          "events": {"tell_end": 0, "strike_on": 0, "strike_off": ns - 1, "recover_end": ns - 1}, "tempo": {"first": [SPIN_T], "learned": [SPIN_T]}, "no_ground": True}
    spin, info, bposes = clip50.build(sp)
    steps = [round(bridge51.hd(spin[i], (0, 0), spin[(i + 1) % ns], (0, 0)), 1) for i in range(ns)]
    print(f"spin: {ns} drawings over {SPIN_T} ticks (holds {sorted(set(sh))}), silhouette steps max {max(steps)} (Run 49: 22 drawings on 2-3 ticks, max "
          f"{max(bridge51.hd(old[i], (0, 0), old[i + 1], (0, 0)) for i in range(te, so - 1)):.1f}); into the spin {bridge51.hd(old[te - 1], (0, 0), spin[0], (0, 0)):.1f}, "
          f"out {bridge51.hd(spin[-1], (0, 0), old[so], (0, 0)):.1f}")
    if "--meter" in sys.argv:
        return
    cells = list(old[:te]) + list(spin) + list(old[so:])
    holds = list(d["holds"][:te]) + sh + list(d["holds"][so:])
    socks = list(d["sockets"][:te]) + [clip49.sockets_for(info["rigs"][i], bposes[i], spin[i], 0) for i in range(ns)] + list(d["sockets"][so:])
    n = len(cells)
    meta = {k: v for k, v in d.items() if k not in ("sockets", "holds", "frames", "events", "hold", "source")}
    meta.update({"frames": n, "holds": holds, "sockets": socks, "events": {"tell_end": te, "strike_on": te, "strike_off": te + ns, "recover_end": n - 1},
                 "hold": [te, te + ns - 1], "spec": "tools/r51r/roll51.py",
                 "source": "Run 49's roll (its curl and uncurl drawings) with the spin baked one drawing a tick on the ball rig (tools/r51r/roll51.py, Run 51 R)"})
    Image.fromarray(bridge51.sheet(cells)).save(OUT / "roll.png")
    (OUT / "roll.json").write_text(json.dumps(meta, separators=(",", ":")), encoding="utf-8", newline="\n")
    sys.path.insert(0, str(ROOT / "tools/r45b"))
    import recolour_clip as RC  # noqa: E402
    for tag in ("red", "gold"):
        tw, _ = bridge51.load(f"roll_{tag}")
        sc = [RC.recolour(c, RC.RAMPS[tag]) for c in spin]
        Image.fromarray(bridge51.sheet(list(tw[:te]) + sc + list(tw[so:]))).save(OUT / f"roll_{tag}.png")
        subprocess.run([sys.executable, str(ROOT / "tools/r46a/snap_palette.py"), str(OUT / f"roll_{tag}.png")], check=True, capture_output=True)
        (OUT / f"roll_{tag}.json").write_text(json.dumps(meta, separators=(",", ":")), encoding="utf-8", newline="\n")
    print(f"-> assets/bosses/rimefang_r51/roll{{,_red,_gold}} ({n} drawings)")


if __name__ == "__main__":
    main()
