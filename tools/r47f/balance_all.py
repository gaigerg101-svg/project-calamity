"""Run 47 lane F: the whole balance table, ON vs OFF, in chunks of 5 seeds (a chunk is ~9 minutes: one call each; finished chunks are skipped, so run it again after a stop).
  python tools/r47f/balance_all.py [--n=10] [--phases=1,2,3] [--dir=proofs/r47/f/bal] [--bot=screen|human]
Prints the per-phase table at the end (balance.py --agg)."""
from __future__ import annotations

import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def main() -> int:
    args = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
    n = int(args.get("n", "10"))
    phases = [int(p) for p in args.get("phases", "1,2,3").split(",")]
    d = ROOT / args.get("dir", "proofs/r47/f/bal")
    d.mkdir(parents=True, exist_ok=True)
    for ph in phases:
        files = []
        for first in range(1, n + 1, 5):
            f = d / f"p{ph}_{first}.json"
            files.append(str(f.relative_to(ROOT)).replace("\\", "/"))
            if f.exists():
                continue
            cnt = min(5, n - first + 1)
            subprocess.run([sys.executable, str(ROOT / "tools/r47f/balance.py"), f"--phase={ph}", f"--n={cnt}", f"--first-seed={first}", f"--out={files[-1]}"] + ([f"--bot={args['bot']}"] if args.get("bot") else []), cwd=ROOT)
        r = subprocess.run([sys.executable, str(ROOT / "tools/r47f/balance.py"), "--agg=" + ",".join(files)], cwd=ROOT, capture_output=True, text=True)
        print(r.stdout, flush=True)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
