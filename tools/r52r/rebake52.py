"""Run 52 R: every Run 50 / 51 clip that draws the LEAP rig is baked again on rig_leap52 (the far legs as their own drawing) into assets/bosses/rimefang_r52/:
the same specs, holds, events and sockets as Run 50 / 51 (tools/r50r/clip50.py, tools/r51r/bridge51.py, flight_ang.py); only the far legs' pixels change.

  python tools/r52r/rebake52.py gallop_in skid flight pounce            Run 50's clips (clip50.build / write, + their _red twins)
  python tools/r52r/rebake52.py x_pounce_flight x_idle_flight           Run 51's bridges (their hand-back is the R52 flight)
  python tools/r52r/rebake52.py flight_ang                              Run 51's angled flight
  (gallop: tools/r52r/gallop52.py)   [--out <dir>] writes elsewhere (a scratch compare)"""
from __future__ import annotations

import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
for sub in ("tools/r49r", "tools/r50r", "tools/r51r", "tools/r52r"):
    sys.path.insert(0, str(ROOT / sub))
import gallop52  # noqa: E402

gallop52.use_rig52()
import bridge51  # noqa: E402
import clip50  # noqa: E402
import flight_ang  # noqa: E402
import tracks50  # noqa: E402

OUT = Path(sys.argv[sys.argv.index("--out") + 1]) if "--out" in sys.argv else ROOT / "assets/bosses/rimefang_r52"
R50_NAMES = ("gallop_in", "skid", "flight", "pounce")
BRIDGES = {"x_pounce_flight": "pounce_flight", "x_idle_flight": "idle_flight"}


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    clip50.STAGE = OUT  # clip50.write(stage=True) writes the clip and its tinted twins there
    bridge51.STAGE = OUT
    bridge51.DIRS = ["rimefang_r52"] + [d for d in bridge51.DIRS if d != "rimefang_r52"]  # a bridge's hand-back / source drawings: the R52 ones first
    flight_ang.OUT = OUT
    for nm in [a for a in sys.argv[1:] if not a.startswith("--") and a != str(OUT) and a != str(OUT).replace("\\", "/")]:
        if nm in R50_NAMES:
            fn, tags = tracks50.SPECS[nm][:2]
            spec = fn() if callable(fn) else getattr(tracks50, fn)()
            frames, info, poses = clip50.build(spec)
            clip50.write(nm, spec, frames, info, poses, tags, True)
            print(nm, len(frames), "drawings", info["holds"][:12], "->", OUT)
        elif nm in BRIDGES:
            frames, poses, rigs, spec = bridge51.build(BRIDGES[nm])
            bridge51.write(BRIDGES[nm], frames, poses, rigs, spec, True)
            print(nm, len(frames), "drawings ->", OUT)
        elif nm == "flight_ang":
            flight_ang.main()
        else:
            raise SystemExit("unknown clip " + nm)


if __name__ == "__main__":
    main()
