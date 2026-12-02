#!/usr/bin/env python3
"""Run 58 lead (from tools/r57/flip.py): flip R58 rows (and Run 57's r57_moonshot) ON or OFF by default, with MIGRATIONS[21] and SAVE_VERSION 21 kept in
step (tests/r8_settings_migration_test.gd). The change is LEFT UNCOMMITTED (Run 57 lesson 6: commit only after the suites on the new default are green).
Every row needs its `const <ROW>_DEFAULT: bool = ...` line in f2_tunables.gd already (exactly one); a missing const is a clean failure, never created.
--file=<path> flips a copy of f2_tunables.gd instead (a dry test).

  python tools/r58/flip.py on r58_tutorial "<why: the look, the walks>"
  python tools/r58/flip.py off r58_flow "<why>"
One site per replace (asserted). Only these flip here: r58_tutorial, r58_boss_std, r58_flow, any later r58_<area>, and r57_moonshot (a new look merges OFF until it passes the lead's eye beside the last build GG saw).
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
F = ROOT / "game" / "ui" / "menus" / "f2_tunables.gd"
NEVER: set[str] = set()
R58_ROWS = {"r58_tutorial", "r58_boss_std", "r58_flow", "r57_moonshot"}


def flippable(r: str) -> bool:
    return r in R58_ROWS or re.fullmatch(r"r58_[a-z0-9_]+", r) is not None


def main() -> int:
    if len(sys.argv) < 4 or sys.argv[1] not in ("on", "off"):
        print(__doc__)
        return 64
    argv = [a for a in sys.argv if not a.startswith("--file=")]
    fpath = next((Path(a[7:]) for a in sys.argv if a.startswith("--file=")), F)
    mode, rows, why = argv[1], [a for a in argv[2:-1]], argv[-1]
    assert mode in ("on", "off") and rows and not (set(rows) & NEVER) and all(flippable(r) for r in rows), "usage: flip.py on|off <r58 row...> \"<why>\""
    s = fpath.read_text(encoding="utf-8")
    for r in rows:
        m = re.findall(r"^const %s_DEFAULT: bool = (true|false).*$" % r.upper(), s, re.M)
        if len(m) != 1:
            print("FLIP FAILED (nothing written): %s has %d `const %s_DEFAULT: bool = ...` line(s) in %s; it needs exactly one (add the row first, flip.py never creates it)"
                  % (r, len(m), r.upper(), fpath.as_posix()))
            return 2
    for r in rows:
        s = re.sub(r"^const %s_DEFAULT: bool = (true|false).*$" % r.upper(),
                   "const %s_DEFAULT: bool = %s  # Run 58 lead: %s" % (r.upper(), "true" if mode == "on" else "false", why.replace("\\", "/")), s, count=1, flags=re.M)
    m21 = re.search(r", 21: \{([^}]*)\}", s)
    cur = [e.strip() for e in m21.group(1).split(", &") if e.strip()] if m21 else []
    ids = [re.match(r'&?"(\w+)"', e if e.startswith("&") else "&" + e).group(1) for e in cur]
    for r in rows:
        if mode == "on" and r not in ids:
            ids.append(r)
        if mode == "off" and r in ids:
            ids.remove(r)
    entry = ", 21: {%s}" % ", ".join('&"%s": [false, true]' % i for i in ids) if ids else ""
    if m21:
        assert s.count(m21.group(0)) == 1
        s = s.replace(m21.group(0), entry)
    else:
        tail = '&"r57_no_fall": [false, true]}}'  # the end of MIGRATIONS[20], the last entry today
        if s.count(tail) != 1:
            print("FLIP FAILED (nothing written): the end of MIGRATIONS[20] (%s) is at %d site(s), not 1" % (tail, s.count(tail)))
            return 3
        s = s.replace(tail, '&"r57_no_fall": [false, true]}%s}' % entry)
    old = re.findall(r"^const SAVE_VERSION: int = (\d+)  # ", s, re.M)
    assert len(old) == 1
    if old[0] == "20" and ids:
        s = s.replace("const SAVE_VERSION: int = 20  # ", "const SAVE_VERSION: int = 21  # Run 58: 21 = the R58 rows the lead turned ON; ", 1)
    fpath.write_text(s, encoding="utf-8", newline="\n")
    print("flip %s: %s; MIGRATIONS[21] = %s (UNCOMMITTED: run the suites on the new default first)" % (mode, ", ".join(rows), ids))
    return 0


if __name__ == "__main__":
    sys.exit(main())
