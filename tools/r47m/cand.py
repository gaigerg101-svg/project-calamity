"""Run 47 lane M: run A's chain on a take into assets/wip/r47m/cand (a candidate; the shipped segment is rebuilt into src/<phase>/ later).
  python tools/r47m/cand.py <take> [<take> ...] [--ticks=24] [--kind=motion]      (pins from tools/r47m/jobs.json; prints the sheet path)"""
from __future__ import annotations
import json, subprocess, sys
from pathlib import Path
ROOT = Path(__file__).resolve().parents[2]
JOBS = json.loads((Path(__file__).parent / "jobs.json").read_text())
o = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--"))
for take in [a for a in sys.argv[1:] if not a.startswith("--")]:
    j = JOBS[take]
    args = [sys.executable, str(ROOT / "tools/r47/clean_desire.py"), "seg", str(ROOT / "assets/wip/r47m/takes" / take), f"--id=c_{take}", f"--clip={j.get('clip', 'x')}",
            f"--form={'monster' if j.get('phase')=='cloister' else 'winged'}", f"--pin-first={j['first']}", f"--pin-last={j['last']}", f"--ticks={o.get('ticks', '24')}", f"--kind={o.get('kind', 'motion')}",
            "--out=assets/wip/r47m/cand", f"--seed={j['seed']}", f"--job={j['job']}", f"--take-name={take}"]
    r = subprocess.run(args, capture_output=True, text=True, timeout=300)
    print(take, (r.stdout.strip().splitlines() or [""])[-1] if r.returncode == 0 else r.stderr[-400:])
    for ln in r.stdout.splitlines():
        if "new drawings" in ln:
            print("  ", ln[:200])
