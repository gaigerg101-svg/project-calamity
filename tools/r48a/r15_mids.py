"""Run 48 lane A item 3: for a segment pinned on two r15 drawings A -> B, the r15 Hall drawings (any p1_* clip of desire_r15) that sit BETWEEN them
(the meter's _diff from A and to B both under the direct A -> B step), best first: the staging candidates (one pinned call a hop through them).

  python tools/r48a/r15_mids.py A B [A B ...]
"""
from __future__ import annotations

import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
for p in ("tools/r47", "tools/r46"):
    sys.path.insert(0, str(ROOT / p))
import clean_desire as CD  # noqa: E402
import fluid_meter as FM  # noqa: E402


def main(argv: list[str]) -> int:
    at = CD.atlas()
    pool = sorted({int(v) for c, a in at.meta["animations"].items() if c.startswith("p1_") for v in a["tick_to_frame"]})
    names = at.meta["frame_names"]
    nums = [int(v) for v in argv[1:]]
    for a, b in zip(nums[0::2], nums[1::2]):
        ca, cb = at.cell(a), at.cell(b)
        direct = FM._diff(ca, cb)
        rows = []
        for x in pool:
            if x in (a, b):
                continue
            cx = at.cell(x)
            da, db = FM._diff(ca, cx), FM._diff(cx, cb)
            if da < direct and db < direct:
                rows.append((max(da, db), da, db, x))
        rows.sort()
        print(f"{a} {names[a]} -> {b} {names[b]}: direct {direct:.1f} %, {len(pool)} p1 drawings")
        for m, da, db, x in rows[:5]:
            print(f"    #{x:4d} {names[x][:26]:26s}  {da:5.1f} / {db:5.1f}  (max {m:.1f})")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
