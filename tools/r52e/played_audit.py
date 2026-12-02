"""Run 52 lane E: the AS-PLAYED audit of a look_e capture (states.txt: tick state state_f clip drawing): per clip, the runs of one drawing in a row (ticks), as the game really played them
(holds stretched, hit-stop, loops included). python tools/r52e/played_audit.py <capture dir> [<capture dir> ...]
Prints: clip  runs=N  longest=L  median=M  distinct=D   and the longest run of every state."""
import sys
from collections import defaultdict
from pathlib import Path


def audit(d: Path) -> None:
    rows = [ln.split() for ln in (d / "states.txt").read_text().splitlines() if ln.strip()]
    if not rows or len(rows[0]) < 5:
        print(d.name, ": no clip/drawing columns (an older capture)")
        return
    runs: dict[str, list[int]] = defaultdict(list)
    by_state: dict[str, int] = defaultdict(int)
    prev = None
    n = 0
    for r in rows:
        key = (r[1], r[3], r[4])
        if key == prev:
            n += 1
        else:
            if prev is not None:
                runs[prev[1]].append(n)
                by_state[prev[0]] = max(by_state[prev[0]], n)
            prev, n = key, 1
    runs[prev[1]].append(n)
    by_state[prev[0]] = max(by_state[prev[0]], n)
    print(f"== {d.name} ({len(rows)} ticks)")
    for clip, rl in sorted(runs.items()):
        s = sorted(rl)
        print(f"  {clip:18s} runs={len(rl):3d} longest={max(rl):3d} median={s[len(s) // 2]:3d}")
    print("  longest hold by state:", dict(by_state))


for a in sys.argv[1:]:
    audit(Path(a))
