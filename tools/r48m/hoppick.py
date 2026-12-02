"""Run 48 M Block B: re-pick a hop's k in-betweens from a take pinned on the hop's two r15 ends, WITHOUT overshoot: every chosen frame's silhouette
top row and left edge (the wing tips) lies between the two ends' (+-3 px) and moves the same way along the chain; among those, the k frames with the
smallest largest pose step (1 - IoU). Prints the current chain beside it.
  python tools/r48m/hoppick.py <take> <phase>/<seg> [k]"""
import itertools
import json
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).parent))
import inbetween as ib  # noqa: E402


def edges(c: np.ndarray) -> tuple[int, int]:
    a = c[..., 3] > 0
    ys = np.where(a.any(1))[0]
    xs = np.where(a.any(0))[0]
    return int(ys.min()), int(xs.min())


def ok_chain(vals: list[int], lo_tol: int = 3) -> bool:
    a, b = vals[0], vals[-1]
    lo, hi = min(a, b) - lo_tol, max(a, b) + lo_tol
    if any(not lo <= v <= hi for v in vals[1:-1]):
        return False
    d = [vals[i + 1] - vals[i] for i in range(len(vals) - 1)]
    return all(x >= -lo_tol for x in d) or all(x <= lo_tol for x in d)


def main(argv: list[str]) -> int:
    take, seg = argv[1], argv[2]
    sh = ib._sheets()
    j = ib._jobs()[take]
    x, y = ib._xy(j, sh)
    m = json.loads((ib.SRC / seg / "seg.json").read_text(encoding="utf-8"))
    news = [e["new"] for e in m["sequence"] if "new" in e]
    k = int(argv[3]) if len(argv) > 3 else len(news)
    raw = ib._frames(take)
    ramp = ib._ramp_for(ib.SRC / seg, sh, x, y)
    cells = {i: ib.clean(raw[i], sh, x, y, ramp)[0] for i in range(1, len(raw))}
    cx, cy = sh.cell(x), sh.cell(y)
    cur = [sh.cell(sh.names.index(f"r47_{m['id']}_{n}")) for n in news]
    ch = [cx] + cur + [cy]
    cur_steps = [round(ib.pose(ch[i], ch[i + 1]), 2) for i in range(len(ch) - 1)]
    cur_e = [edges(c) for c in ch]
    print(f"{take} {seg}: current {len(cur)} in-betweens, steps {cur_steps}, top rows {[e[0] for e in cur_e]}, left cols {[e[1] for e in cur_e]}")
    ed = {i: edges(c) for i, c in cells.items()}
    memo: dict[tuple[int, int], float] = {}

    def P(a: int, b: int) -> float:
        if (a, b) not in memo:
            ca = cx if a == -1 else cells[a]
            cb = cy if b == -2 else cells[b]
            memo[(a, b)] = ib.pose(ca, cb)
        return memo[(a, b)]

    best = None
    for combo in itertools.combinations(sorted(cells), k):
        tops = [edges(cx)[0]] + [ed[i][0] for i in combo] + [edges(cy)[0]]
        lefts = [edges(cx)[1]] + [ed[i][1] for i in combo] + [edges(cy)[1]]
        if not (ok_chain(tops) and ok_chain(lefts)):
            continue
        chain = [-1] + list(combo) + [-2]
        st = [P(chain[i], chain[i + 1]) for i in range(len(chain) - 1)]
        if best is None or max(st) < max(best[1]):
            best = (combo, st, tops, lefts)
    if best is None:
        print("  no combination without overshoot")
        return 1
    print(f"  best frames {best[0]}: steps {[round(v, 2) for v in best[1]]} (max {max(best[1]):.2f}), top rows {best[2]}, left cols {best[3]}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
