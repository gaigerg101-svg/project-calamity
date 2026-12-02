"""Run 52 R (polish: the claws' read, 46 % dodged by the person bot): rake1 with a CLEARER COIL, never a shorter or longer tell. Run 50's rake (tools/r50r/tracks50.py rake_spec:
the lean and the draw-back on 30 ones, then the strike) is baked again with
  * the tell's lean played over drawings 0-23 (the same pose range, 24 ticks) and the PEAK held 6 ticks as ONE drawing (a freeze before the strike: the pose that says "now"): the
    tell is still 30 ticks of the clip (24 + 6), and the game stretches it to the table's 36 / 28 as before;
  * the lean's amplitude x LEAN (pitch, dx, drop, head, the paw's draw-back) up to the peak only: the strike and the recovery keep Run 50's tracks.
  python tools/r52r/rake52.py [--lean=1.5] [--out=<dir>] [--ship]   -> <out>/rake1{,_red,_gold}.{png,json}   (default: tools/r52r/staged; --ship: assets/bosses/rimefang_r52/)"""
from __future__ import annotations

import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
for sub in ("tools/r49r", "tools/r50r", "tools/r51r", "tools/r46a"):
    sys.path.insert(0, str(ROOT / sub))
import clip50  # noqa: E402
import tracks50  # noqa: E402
from rig46 import Track  # noqa: E402

PEAK = 29.0


def lean_track(tr: Track, k: float) -> Track:
    """The same track with every value of a key at or before the peak (tick <= 29) times k (a float or a tuple); later keys unchanged."""
    keys = []
    for key in tr.keys:
        t, v, *e = key
        if t <= PEAK + 1e-9:
            v = tuple(float(x) * k for x in v) if isinstance(v, (tuple, list)) else float(v) * k
        keys.append((t, v, *e))
    return Track(keys)


def spec(lean: float = 1.5, freeze: int = 6) -> dict:
    sp = tracks50.rake_spec()
    tr = sp["tracks"]
    for name in ("pitch", "dx", "drop", "head_p", "nf"):
        tr[name] = lean_track(tr[name], lean)
    n_lean = 30 - freeze  # drawings 0..n_lean-1 on ones, the peak drawing n_lean held `freeze`
    tell = [1] * n_lean + [freeze]
    strike = sp["segments"][1]
    recover = sp["segments"][2]
    samples = [PEAK * k / n_lean for k in range(n_lean)] + [PEAK] + [30.0, 31.0, 32.0, 34.0, 35.0, 36.0, 37.0, 38.0, 39.0] + [40.0 + k * 26.0 / 25.0 for k in range(25)]
    holds = tell + strike + recover
    starts = [sum(holds[:i]) for i in range(len(holds))]
    nt = len(tell)
    assert sum(tell) == 30 and len(samples) == len(holds), (sum(tell), len(samples), len(holds))
    sp["sample_shift"] = {i: samples[i] - starts[i] for i in range(len(holds))}
    sp["segments"] = [tell, strike, recover]
    sp["arc"] = {nt: {"from": 28.5, "to": 30.0}, nt + 1: {"from": 29.6, "to": 31.0}}
    stretch = {nt: 1.04, nt + 1: 1.16, nt + 2: 1.14, nt + 3: 1.10, nt + 4: 1.06, nt + 5: 1.03}
    sp["extra"] = {i: {"nf_up": {"sy": v}, "nf_lo": {"sy": v}} for i, v in stretch.items()}
    sp["keys"] = {"hit": [nt + 2], "coil": [n_lean]}
    sp["smears"] = [nt, nt + 1]
    sp["recock"] = [int(15 * n_lean / 30), n_lean - 1]  # the re-cock between swipes replays the lean, never the freeze
    n = len(holds)
    sp["events"] = {"tell_end": nt, "strike_on": nt, "strike_off": nt + len(strike), "recover_end": n - 1}
    sp["tempo"] = {"first": [30, 10, 26], "learned": [16, 10, 26]}
    return sp


def main() -> None:
    a = dict(x[2:].split("=", 1) for x in sys.argv[1:] if x.startswith("--") and "=" in x)
    out = ROOT / "assets/bosses/rimefang_r52" if "--ship" in sys.argv else Path(a.get("out", str(HERE / "staged")))
    out.mkdir(parents=True, exist_ok=True)
    clip50.STAGE = out
    sp = spec(float(a.get("lean", "1.5")), int(a.get("freeze", "6")))
    frames, info, poses = clip50.build(sp)
    clip50.write("rake1", sp, frames, info, poses, ["red", "gold"], True)
    import json
    for nm in ("rake1", "rake1_red", "rake1_gold"):
        p = out / f"{nm}.json"
        d = json.loads(p.read_text(encoding="utf-8"))
        d["spec"] = "tools/r52r/rake52.py"
        d["source"] = "Run 50's rake1 with a clearer coil (tools/r52r/rake52.py, Run 52 R): the lean x%s over 24 ticks, the peak held 6 as one drawing (key coil), strike and recover Run 50's" % a.get("lean", "1.5")
        p.write_text(json.dumps(d, separators=(",", ":")), encoding="utf-8", newline=chr(10))
    print("rake1:", len(frames), "drawings, holds", info["holds"][:30], "->", out)


if __name__ == "__main__":
    main()
