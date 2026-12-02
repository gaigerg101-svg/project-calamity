#!/usr/bin/env python3
"""Run 60 lead (from tools/r59/flip.py): flip R60 rows (and Run 59's r59_final_boss) ON or OFF by default, with MIGRATIONS[23] and SAVE_VERSION 23 kept in
step (tests/r8_settings_migration_test.gd). The change is LEFT UNCOMMITTED (Run 57 lesson 6: commit only after the suites on the new default are green).
Every row needs its `const <ROW>_DEFAULT: bool = ...` line in f2_tunables.gd already (exactly one); a missing const is a clean failure, never created.
--file=<path> flips a copy of f2_tunables.gd instead (a dry test).

  python tools/r60/flip.py on r60_opening "<why: the look, the walks>"
  python tools/r60/flip.py off r60_sfx "<why>"
One site per replace (asserted). Only these flip here: the six R60 rows, r59_final_boss and any later r60_<area> (a new look merges OFF until it passes the lead's eye beside the last build GG saw).
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
F = ROOT / "game" / "ui" / "menus" / "f2_tunables.gd"
NEVER: set[str] = set()
R60_ROWS = {"r60_opening", "r60_frame", "r60_checkpoints", "r60_upgrades", "r60_sfx", "r60_music", "r59_final_boss"}


def flippable(r: str) -> bool:
    return r in R60_ROWS or re.fullmatch(r"r60_[a-z0-9_]+", r) is not None


def main() -> int:
    if len(sys.argv) < 4 or sys.argv[1] not in ("on", "off"):
        print(__doc__)
        return 64
    argv = [a for a in sys.argv if not a.startswith("--file=")]
    fpath = next((Path(a[7:]) for a in sys.argv if a.startswith("--file=")), F)
    mode, rows, why = argv[1], [a for a in argv[2:-1]], argv[-1]
    assert mode in ("on", "off") and rows and not (set(rows) & NEVER) and all(flippable(r) for r in rows), "usage: flip.py on|off <r60 row...> \"<why>\""
    s = fpath.read_text(encoding="utf-8")
    for r in rows:
        m = re.findall(r"^const %s_DEFAULT: bool = (true|false).*$" % r.upper(), s, re.M)
        if len(m) != 1:
            print("FLIP FAILED (nothing written): %s has %d `const %s_DEFAULT: bool = ...` line(s) in %s; it needs exactly one (add the row first, flip.py never creates it)"
                  % (r, len(m), r.upper(), fpath.as_posix()))
            return 2
    for r in rows:
        s = re.sub(r"^const %s_DEFAULT: bool = (true|false).*$" % r.upper(),
                   "const %s_DEFAULT: bool = %s  # Run 60 lead: %s" % (r.upper(), "true" if mode == "on" else "false", why.replace("\\", "/")), s, count=1, flags=re.M)
    m23 = re.search(r", 23: \{([^}]*)\}", s)
    cur = [e.strip() for e in m23.group(1).split(", &") if e.strip()] if m23 else []
    ids = [re.match(r'&?"(\w+)"', e if e.startswith("&") else "&" + e).group(1) for e in cur]
    for r in rows:
        if mode == "on" and r not in ids:
            ids.append(r)
        if mode == "off" and r in ids:
            ids.remove(r)
    entry = ", 23: {%s}" % ", ".join('&"%s": [false, true]' % i for i in ids) if ids else ""
    if m23:
        assert s.count(m23.group(0)) == 1
        s = s.replace(m23.group(0), entry)
    else:
        tail = '&"r59_path": [false, true]}}'  # the end of MIGRATIONS[22], the last entry today
        if s.count(tail) != 1:
            print("FLIP FAILED (nothing written): the end of MIGRATIONS[22] (%s) is at %d site(s), not 1" % (tail, s.count(tail)))
            return 3
        s = s.replace(tail, '&"r59_path": [false, true]}%s}' % entry)
    old = re.findall(r"^const SAVE_VERSION: int = (\d+)  # ", s, re.M)
    assert len(old) == 1
    if old[0] == "22" and ids:
        s = s.replace("const SAVE_VERSION: int = 22  # ", "const SAVE_VERSION: int = 23  # Run 60: 23 = the R60 rows the lead turned ON; ", 1)
    elif old[0] == "23" and not ids and "const SAVE_VERSION: int = 23  # Run 60: 23 = the R60 rows the lead turned ON; " in s:  # Run 60: every row OFF again: back to 22
        s = s.replace("const SAVE_VERSION: int = 23  # Run 60: 23 = the R60 rows the lead turned ON; ", "const SAVE_VERSION: int = 22  # ", 1)
    fpath.write_text(s, encoding="utf-8", newline="\n")
    print("flip %s: %s; MIGRATIONS[23] = %s (UNCOMMITTED: run the suites on the new default first)" % (mode, ", ".join(rows), ids))
    return 0


if __name__ == "__main__":
    sys.exit(main())
