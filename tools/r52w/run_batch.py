#!/usr/bin/env python3
"""Run 52 W: run a slice of a suite list through tools/r47f/run_suite.py, one line per suite (a failing suite lists its first failing cases).
  python tools/r52w/run_batch.py <list file> <from> <to> <out file>
Needs CALAMITY_RUN_DIR / CALAMITY_USER_TAG / CALAMITY_GODOT_SLOT in the environment."""
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "r47f"))
sys.path.insert(0, str(ROOT / "tools"))
from run_suite import run_suite  # noqa: E402

names = [ln.strip() for ln in Path(sys.argv[1]).read_text().splitlines() if ln.strip()]
a, b = int(sys.argv[2]), int(sys.argv[3])
out = Path(sys.argv[4])
for s in names[a:b]:
    ok, st, bad = run_suite(s, 560)
    line = f"{'PASS' if ok else 'FAIL'} {s}: {st.replace('Statistics: ', '')}"
    if not ok:
        line += " || " + " | ".join(x.strip()[:260] for x in bad[:4])
    with out.open("a", encoding="utf-8") as f:
        f.write(line + "\n")
    print(line[:200], flush=True)
