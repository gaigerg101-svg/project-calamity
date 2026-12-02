"""Run 48 lane A: where Run 47 skipped a take's frame (keep= / stride=) between two drawings it kept, the skipped frame is a FREE in-between (the same
take, the same texture, no generation). Lists every kept pair with a skipped frame between, its step (the meter's _diff on the built cells) and holds.
  python tools/r48a/free_frames.py [--min=72]"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
for p in ("tools/r47", "tools/r46"):
    sys.path.insert(0, str(ROOT / p))
import build_hall as BH  # noqa: E402
import clean_desire as CD  # noqa: E402
import fluid_meter as FM  # noqa: E402


def main(argv: list[str]) -> int:
    o = dict(a[2:].split("=", 1) for a in argv[1:] if a.startswith("--") and "=" in a)
    lo = float(o.get("min", "72"))
    for sid, (take, clip, pf, pl, opts) in BH.SEGS.items():
        d = CD.DEFAULT_OUT / "hall" / sid
        if not (d / "seg.json").exists():
            continue
        m = json.loads((d / "seg.json").read_text(encoding="utf-8"))
        files = sorted((CD.TAKES / take).glob("f*.png"), key=lambda p: int(p.stem[1:]))
        n_raw = len(files) - 2  # load_take drops the first and the last
        if "keep" in opts:
            sel = [int(v) for v in opts["keep"].split(",")]
        elif "stride" in opts:
            st = int(opts["stride"])
            sel = list(range(n_raw - 1, -1, -st))[::-1]
        else:
            continue
        if "r48" in str(m["source"].get("take", "")) or "+" in str(m["source"].get("take", "")):
            continue  # already staged by tools/r48a/stage_hall.py
        f = np.array(Image.open(d / "frames.png").convert("RGBA"))
        cells = [f[:, k * 160:(k + 1) * 160] for k in range(f.shape[1] // 160)]
        if len(cells) != len(sel):
            continue
        for k in range(len(sel) - 1):
            if sel[k + 1] - sel[k] < 2:
                continue
            dd = FM._diff(cells[k], cells[k + 1])
            if dd >= lo:
                print(f"{sid:12s} {clip:20s} kept f{sel[k] + 1} > f{sel[k + 1] + 1}: {dd:.1f} %  free: {', '.join('f%d' % (i + 1) for i in range(sel[k] + 1, sel[k + 1]))}  holds {m['holds']}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
