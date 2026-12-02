"""Run 48 M: for a hop take (pinned on the hop's ends X -> Y), the k frames that make the most even pose steps X -> f1 -> .. -> fk -> Y (min of the largest
step), beside the hop's current in-betweens. python tools/r48m/hopscore.py <take> <phase>/<seg> <k>"""
import itertools, json, sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).parent))
import inbetween as ib  # noqa: E402


def main(argv):
    take, seg, k = argv[1], argv[2], int(argv[3])
    sh = ib._sheets()
    j = ib._jobs()[take]
    x, y = ib._xy(j, sh)
    raw = ib._frames(take)
    ramp = ib._ramp_for(ib.SRC / seg, sh, x, y)
    cells = {i: ib.clean(raw[i], sh, x, y, ramp)[0] for i in range(1, len(raw))}
    cx, cy = sh.cell(x), sh.cell(y)
    memo = {}
    def P(a, b):
        key = (id(a), id(b))
        if key not in memo:
            memo[key] = ib.pose(a, b)
        return memo[key]
    m = json.loads((ib.SRC / seg / "seg.json").read_text(encoding="utf-8"))
    cur = [sh.cell(sh.names.index(f"r47_{m['id']}_{e['new']}")) for e in m["sequence"] if "new" in e]
    chain = [cx] + cur + [cy]
    cur_steps = [round(P(chain[i], chain[i + 1]), 2) for i in range(len(chain) - 1)]
    best = None
    for combo in itertools.combinations(sorted(cells), k):
        ch = [cx] + [cells[i] for i in combo] + [cy]
        st = [P(ch[i], ch[i + 1]) for i in range(len(ch) - 1)]
        if best is None or max(st) < max(best[1]):
            best = (combo, st)
    print(f"{take} {seg}: current steps {cur_steps} (max {max(cur_steps)}); best frames {best[0]} steps {[round(v, 2) for v in best[1]]} (max {max(best[1]):.2f})")


if __name__ == "__main__":
    main(sys.argv)
