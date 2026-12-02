"""Run 47 lane A: the run list of the plays of one id in a census log: how a clip really plays (drawing index x ticks), to tell a designed hold from a hit-stop freeze.
  python tools/r47/play_runs.py <log.jsonl> <stage> <id> [--n=4] [--min=8]"""
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/r47lead"))
import census as C  # noqa: E402

args = [a for a in sys.argv[1:] if not a.startswith("--")]
o = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
log, stage, want = args[0], args[1], args[2]
rows = []
for ln in Path(log).read_text(encoding="utf-8").splitlines():
    if ln.startswith("{"):
        d = json.loads(ln)
        if d.get("st") == stage:
            rows.append((int(d["t"]), str(d["id"]), int(d["i"])))
rows.sort()
n = 0
for pid, t in C.plays(rows):
    if pid != want or len(t) < int(o.get("min", 8)):
        continue
    r = []
    for k, i in enumerate(t):
        if k and i == t[k - 1]:
            r[-1][1] += 1
        else:
            r.append([i, 1])
    print(len(t), "ticks:", " ".join(f"{i}x{l}" for i, l in r))
    n += 1
    if n >= int(o.get("n", 4)):
        break
