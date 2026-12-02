"""Run 09 lane C (C5): wire GG's sound picks from the pick page into the game.

  python tools/sound/wire_r9_picks.py "1A 2C 5K 9X ..."     (GG's reply line from proofs/sfx_pick/index.html)
  python tools/sound/wire_r9_picks.py --lead-default          (every row's A: the lead's default until GG confirms)

For each row: A/B/C = copy that candidate's 4 takes to audio/sfx/r9/r9_<event>_01..04.wav and set data/sfx_map.json
events.<event>.layers = [{files: [the 4 names], db: 0}] and pick = "<cell> (GG)" or "<cell> (lead default, GG to confirm)".
K = keep what the game has (layers emptied: the old sound plays). X = none fit (layers emptied, listed for a new round).
Rows GG did not mention get the lead default when --lead-default is given with a reply (fills the gaps), else stay as they are.
The files are the page's own, already measured (tools/sound/check_r9_sfx.py): onset <= 2 ms, peak <= -3 dBFS, no clipping.
"""
from __future__ import annotations

import json
import re
import sys
from pathlib import Path

import numpy as np
import soundfile as sf

LOOPS = {"wing_flight"}  # a flight loop has no event to land on (tests/r5_b4 skips loop layers)

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "proofs" / "sfx_pick" / "snd"
DST = ROOT / "audio" / "sfx" / "r9"
MAP = ROOT / "data" / "sfx_map.json"


def game_trim(x: np.ndarray, sr: int) -> np.ndarray:
    """The game's own onset rule (tests/r5_b4: the 2 ms RMS envelope reaches 12 dB under its peak within a frame): cut so that
    point sits 3 ms in, 1 ms fade-in. The page's files met the -20 dB rule; a swell (a chime) can need a few ms more trimmed."""
    w = max(1, int(sr * 0.002))
    env = np.sqrt(np.convolve(x * x, np.ones(w) / w, mode="same"))
    on = int(np.argmax(env >= env.max() * 10 ** (-12 / 20.0)))
    start = max(0, on - int(sr * 0.003))
    y = x[start:].copy()
    f = int(sr * 0.001)
    y[:f] *= np.linspace(0, 1, f)
    return y


def main() -> int:
    args = sys.argv[1:]
    lead_default = "--lead-default" in args
    reply = " ".join(a for a in args if not a.startswith("--"))
    picks: dict[int, str] = {int(n): c.upper() for n, c in re.findall(r"(\d+)\s*([ABCKXabckx])", reply)}
    data = json.loads(MAP.read_text(encoding="utf-8"))
    events = list(data["events"].keys())
    DST.mkdir(parents=True, exist_ok=True)
    who: dict[int, str] = {}
    for i, ev in enumerate(events, start=1):
        cell = picks.get(i)
        if cell is not None:
            who[i] = "GG"
        elif lead_default:
            cell, who[i] = "A", "lead default, GG to confirm"
        else:
            continue
        e = data["events"][ev]
        for old in DST.glob(f"r9_{ev}_0*.wav"):
            old.unlink()
        if cell in "ABC":
            names = []
            for k in range(1, 5):
                src = SRC / f"{ev}_{cell}_{k:02d}.wav"
                if not src.exists():
                    continue
                name = f"r9_{ev}_{k:02d}"
                x, sr = sf.read(src, dtype="float64")
                x = game_trim(x, sr)
                sf.write(DST / f"{name}.wav", x.astype(np.float32), sr, subtype="PCM_16")
                names.append(name)
            e["layers"] = [{"files": names, "db": 0.0}]
            if ev in LOOPS:
                e["layers"][0]["loop"] = True
        else:
            e["layers"] = []
        e["pick"] = f"{cell} ({who[i]})"
        print(f"{i:2d} {ev:22s} -> {e['pick']}  files {len(e['layers'][0]['files']) if e['layers'] else 0}")
    with open(MAP, "w", encoding="utf-8", newline="\n") as fh:  # LF, as the repo keeps it
        fh.write(json.dumps(data, indent=1) + "\n")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
