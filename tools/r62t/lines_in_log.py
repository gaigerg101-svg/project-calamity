"""Run 62 T (D1): count the lines of talk a walk DREW, from its walk_stdout.txt (the R62_LINE prints of game/story/r62_lines.gd).

    python tools/r62t/lines_in_log.py <walk dir or walk_stdout.txt> [--max=0]

Prints one row per drawn line (n, kind, id, scene), the totals by kind, and LINES <n> PASS|FAIL against --max (default 0).
A log with no "R62_LINES ARMED" says NOT ARMED (the walk did not pass Story.begin: its count means nothing) and exits 2.
The walk keeps only the last 200,000 characters of stdout: the running total in the last R62_LINE row is the count even if early rows fell off.
"""
from __future__ import annotations

import sys
from pathlib import Path


def main() -> int:
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    mx = 0
    for a in sys.argv[1:]:
        if a.startswith("--max="):
            mx = int(a.split("=", 1)[1])
    if not args:
        print(__doc__)
        return 2
    p = Path(args[0])
    if p.is_dir():
        p = p / "walk_stdout.txt"
    text = p.read_text(encoding="utf-8", errors="replace")
    armed = "R62_LINES ARMED" in text
    rows = [ln.split() for ln in text.splitlines() if ln.startswith("R62_LINE ")]
    total = max((int(r[1]) for r in rows if len(r) > 1 and r[1].isdigit()), default=0)
    kinds: dict[str, int] = {}
    for r in rows:
        if len(r) >= 5:
            print(f"  {r[1]:>4} {r[2]:<9} {r[3]:<28} {r[4]}")
            kinds[r[2]] = kinds.get(r[2], 0) + 1
    print("by kind:", ", ".join(f"{k} {v}" for k, v in sorted(kinds.items())) or "none")
    if not armed:
        print(f"LINES {total} NOT ARMED (no Story.begin in this log)")
        return 2
    ok = total <= mx
    print(f"LINES {total} {'PASS' if ok else 'FAIL'} (max {mx})")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
