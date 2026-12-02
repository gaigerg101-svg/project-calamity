#!/usr/bin/env python3
"""Run 57 lead (from tools/r56/flip.py): flip R57 rows ON or OFF by default, with MIGRATIONS[20] and SAVE_VERSION 20 kept in step (tests/r57_lead_migration_test.gd).
Before the first flip: f2_tunables.gd needs one `const R57_<ROW>_DEFAULT: bool = false` line per row (the regex below must find exactly one).

  python tools/r57/flip.py on r57_boss "<why: the look, the walks>"
  python tools/r57/flip.py off r57_no_fall "<why>"
One site per replace (asserted). Only the R57 rows flip here: r57_boss, r57_no_fall, r57_moonshot, r57_lines (a new look merges OFF until it passes the lead's eye beside the last build GG saw).
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
F = ROOT / "game" / "ui" / "menus" / "f2_tunables.gd"
NEVER: set[str] = set()
R57_ROWS = {"r57_boss", "r57_no_fall", "r57_moonshot", "r57_lines"}


def main() -> int:
    if len(sys.argv) < 4 or sys.argv[1] not in ("on", "off"):
        print(__doc__)
        return 64
    mode, rows, why = sys.argv[1], [a for a in sys.argv[2:-1]], sys.argv[-1]
    assert mode in ("on", "off") and rows and not (set(rows) & NEVER) and set(rows) <= R57_ROWS, "usage: flip.py on|off <r57 row...> \"<why>\""
    s = F.read_text(encoding="utf-8")
    for r in rows:
        m = re.findall(r"^const %s_DEFAULT: bool = (true|false).*$" % r.upper(), s, re.M)
        assert len(m) == 1, (r, len(m))
        s = re.sub(r"^const %s_DEFAULT: bool = (true|false).*$" % r.upper(),
                   "const %s_DEFAULT: bool = %s  # Run 57 lead: %s" % (r.upper(), "true" if mode == "on" else "false", why.replace("\\", "/")), s, count=1, flags=re.M)
    m20 = re.search(r", 20: \{([^}]*)\}", s)
    cur = [e.strip() for e in m20.group(1).split(", &") if e.strip()] if m20 else []
    ids = [re.match(r'&?"(\w+)"', e if e.startswith("&") else "&" + e).group(1) for e in cur]
    for r in rows:
        if mode == "on" and r not in ids:
            ids.append(r)
        if mode == "off" and r in ids:
            ids.remove(r)
    entry = ", 20: {%s}" % ", ".join('&"%s": [false, true]' % i for i in ids) if ids else ""
    if m20:
        assert s.count(m20.group(0)) == 1
        s = s.replace(m20.group(0), entry)
    else:
        tail = '&"r56_anim": [false, true]}}'  # the end of MIGRATIONS[19], the last entry today
        assert s.count(tail) == 1
        s = s.replace(tail, '&"r56_anim": [false, true]}%s}' % entry)
    old = re.findall(r"^const SAVE_VERSION: int = (\d+)  # ", s, re.M)
    assert len(old) == 1
    if old[0] == "19" and ids:
        s = s.replace("const SAVE_VERSION: int = 19  # ", "const SAVE_VERSION: int = 20  # Run 57: 20 = the R57 rows the lead turned ON; ", 1)
    F.write_text(s, encoding="utf-8", newline="\n")
    print("flip %s: %s; MIGRATIONS[20] = %s" % (mode, ", ".join(rows), ids))
    return 0


if __name__ == "__main__":
    sys.exit(main())
