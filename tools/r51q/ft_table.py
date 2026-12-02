"""Run 51 lane Q: the real frame times of an audit capture run without --fixed-fps (tools/r51q/audit_capture.py ... --realtime=1 --png=0): per brain
state the frames, the mean, p99 and worst frame (ms), frames over 20 / 33 ms; and the 8 worst frames with their tick, state and drawing.
  python tools/r51q/ft_table.py <capture dir> [<capture dir> ...]"""
from __future__ import annotations

import json
import sys
from pathlib import Path


def main() -> int:
    for a in sys.argv[1:]:
        d = Path(a)
        rows = json.loads((d / "ft.json").read_text(encoding="utf-8"))
        if not rows:
            print(d.name, "no frames")
            continue
        rows = rows[30:]  # the first half-second: the room still loading
        by: dict[str, list[float]] = {}
        phys: dict[str, list[float]] = {}
        for r in rows:
            k, ms, br, clip = r[0], r[1], r[2], r[3]
            by.setdefault(br or "-", []).append(float(ms))
            if len(r) > 4:
                phys.setdefault(br or "-", []).append(float(r[4]))
        allv = sorted(float(r[1]) for r in rows)
        p99 = allv[int(len(allv) * 0.99) - 1]
        print(f"== {d.name}: {len(rows)} frames, mean {sum(allv) / len(allv):.1f} ms, p99 {p99:.1f}, worst {allv[-1]:.1f}, > 20 ms: {sum(1 for v in allv if v > 20)}, > 33 ms: {sum(1 for v in allv if v > 33)}")
        for br, v in sorted(by.items(), key=lambda x: -max(x[1])):
            v2 = sorted(v)
            ph = sorted(phys.get(br, [0.0]))
            print(f"   {br:9s} {len(v):5d} frames  mean {sum(v) / len(v):5.1f}  p99 {v2[max(0, int(len(v2) * 0.99) - 1)]:5.1f}  worst {v2[-1]:6.1f}  >20ms {sum(1 for x in v if x > 20)}"
                  f"  | physics step (script) mean {sum(ph) / len(ph):4.1f} worst {ph[-1]:5.1f} ms")
        worst = sorted(rows, key=lambda r: -float(r[1]))[:8]
        print("   worst frames:", "; ".join(f"k{r[0]} {r[1]} ms {r[2]} {r[3]}" + (f" (phys {r[4]})" if len(r) > 4 else "") for r in worst))
    return 0


if __name__ == "__main__":
    sys.exit(main())
