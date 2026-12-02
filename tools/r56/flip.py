#!/usr/bin/env python3
"""Run 56 lead (from tools/r55/flip.py): flip R56 rows ON or OFF by default, with MIGRATIONS[19] and SAVE_VERSION 19 kept in step (tests/r56_lead_migration_test.gd).

  python tools/r56/flip.py on r56_tutorial r56_ghost "<why: the look, the walks>"
  python tools/r56/flip.py off r56_tutorial "<why>"
One site per replace (asserted). Only the six R56 rows flip here: r56_tutorial, r56_ghost, r56_recap, r56_backgrounds, r56_anim, r56_assets (a new look merges OFF until it passes the lead's eye beside the last build GG saw).
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
F = ROOT / "game" / "ui" / "menus" / "f2_tunables.gd"
NEVER: set[str] = set()
R56_ROWS = {"r56_tutorial", "r56_ghost", "r56_recap", "r56_backgrounds", "r56_anim", "r56_assets"}


def main() -> int:
    if len(sys.argv) < 4 or sys.argv[1] not in ("on", "off"):
        print(__doc__)
        return 64
    mode, rows, why = sys.argv[1], [a for a in sys.argv[2:-1]], sys.argv[-1]
    assert mode in ("on", "off") and rows and not (set(rows) & NEVER) and set(rows) <= R56_ROWS, "usage: flip.py on|off <r56 row...> \"<why>\""
    s = F.read_text(encoding="utf-8")
    for r in rows:
        m = re.findall(r"^const %s_DEFAULT: bool = (true|false).*$" % r.upper(), s, re.M)
        assert len(m) == 1, (r, len(m))
        s = re.sub(r"^const %s_DEFAULT: bool = (true|false).*$" % r.upper(),
                   "const %s_DEFAULT: bool = %s  # Run 56 lead: %s" % (r.upper(), "true" if mode == "on" else "false", why.replace("\\", "/")), s, count=1, flags=re.M)
    m19 = re.search(r", 19: \{([^}]*)\}", s)
    cur = [e.strip() for e in m19.group(1).split(", &") if e.strip()] if m19 else []
    ids = [re.match(r'&?"(\w+)"', e if e.startswith("&") else "&" + e).group(1) for e in cur]
    for r in rows:
        if mode == "on" and r not in ids:
            ids.append(r)
        if mode == "off" and r in ids:
            ids.remove(r)
    entry = ", 19: {%s}" % ", ".join('&"%s": [false, true]' % i for i in ids) if ids else ""
    if m19:
        assert s.count(m19.group(0)) == 1
        s = s.replace(m19.group(0), entry)
    else:
        tail = '&"r55_new_enemies": [false, true]}}'
        assert s.count(tail) == 1
        s = s.replace(tail, '&"r55_new_enemies": [false, true]}%s}' % entry)
    old = re.findall(r"^const SAVE_VERSION: int = (\d+)  # ", s, re.M)
    assert len(old) == 1
    if old[0] == "18" and ids:
        s = s.replace("const SAVE_VERSION: int = 18  # ", "const SAVE_VERSION: int = 19  # Run 56: 19 = the R56 rows the lead turned ON; ", 1)
    F.write_text(s, encoding="utf-8", newline="\n")
    print("flip %s: %s; MIGRATIONS[19] = %s" % (mode, ", ".join(rows), ids))
    return 0


if __name__ == "__main__":
    sys.exit(main())
