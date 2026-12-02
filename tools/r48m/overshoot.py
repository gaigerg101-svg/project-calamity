"""Run 48 M Block B: every staged hop (a segment whose first and last entries are r15 pins and whose middle is new drawings) of the Cloister and the
Fall, ranked by OVERSHOOT: how far its in-betweens' silhouette top row / left edge / right edge / bottom row leave the range of the two pins (px). An
in-between that lifts the wings above both ends (or drops them below) is the up-down flick the lead called choppy on cast_open.
  python tools/r48m/overshoot.py [--min=6]"""
import json
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).parent))
import inbetween as ib  # noqa: E402


def box(c: np.ndarray) -> tuple[int, int, int, int]:
    a = c[..., 3] > 0
    ys = np.where(a.any(1))[0]
    xs = np.where(a.any(0))[0]
    return int(ys.min()), int(xs.min()), int(xs.max()), int(ys.max())


def main(argv: list[str]) -> int:
    args = dict(a[2:].split("=", 1) for a in argv[1:] if a.startswith("--") and "=" in a)
    lo = int(args.get("min", "6"))
    sh = ib._sheets()
    rows = []
    for sd in sorted((ib.SRC).glob("*/*/seg.json")):
        if sd.parent.parent.name not in ("cloister", "fall"):
            continue
        m = json.loads(sd.read_text(encoding="utf-8"))
        seq = m["sequence"]
        if len(seq) < 3 or "ref" not in seq[0] or "ref" not in seq[-1] or int(seq[0]["ref"]) == int(seq[-1]["ref"]):
            continue  # not a hop (a breath loop pins the same drawing at both ends)
        name = f"r47_{m['id']}_"
        if name + "0" not in sh.names:
            continue  # a clone (cl_kh_Ns ...) dedupes onto its twin's names
        bx, by = box(sh.cell(int(seq[0]["ref"]))), box(sh.cell(int(seq[-1]["ref"])))
        worst, what = 0, ""
        for e in seq[1:-1]:
            if "new" not in e:
                continue
            b = box(sh.cell(sh.names.index(name + str(e["new"]))))
            for k, lab in enumerate(("top", "left", "right", "bottom")):
                lo_k, hi_k = min(bx[k], by[k]), max(bx[k], by[k])
                o = max(lo_k - b[k], b[k] - hi_k, 0)
                if o > worst:
                    worst, what = o, f"{lab} {b[k]} outside [{lo_k}, {hi_k}] (new {e['new']})"
        if worst >= lo:
            rows.append((worst, m["clip"], m["id"], int(seq[0]["ref"]), int(seq[-1]["ref"]), what))
    for r in sorted(rows, reverse=True):
        print(f"{r[0]:3d} px  {r[1]:22s} {r[2]:14s} {r[3]} -> {r[4]}  {r[5]}")
    print(f"{len(rows)} hops overshoot >= {lo} px")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
