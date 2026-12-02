#!/usr/bin/env python3
"""Run 54 lead: flip R54 rows ON or OFF by default, with MIGRATIONS[17] and SAVE_VERSION 17 kept in step (tests/r54_lead_migration_test.gd).

  python tools/r54/flip.py on r54_fixes r54_move_fixes "<why: the look, the walks>"
  python tools/r54/flip.py off r54_fixes "<why>"
One site per replace (asserted). R54 MOVE ASSISTS and R54 BEGIN PARTS never flip here (GG's feel; the showcase).
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
F = ROOT / "game" / "ui" / "menus" / "f2_tunables.gd"
NEVER = {"r54_move_assists", "r54_begin"}


def main() -> int:
    mode, rows, why = sys.argv[1], [a for a in sys.argv[2:-1]], sys.argv[-1]
    assert mode in ("on", "off") and rows and not (set(rows) & NEVER), "usage: flip.py on|off <row...> \"<why>\""
    s = F.read_text(encoding="utf-8")
    for r in rows:
        m = re.findall(r"^const %s_DEFAULT: bool = (true|false).*$" % r.upper(), s, re.M)
        assert len(m) == 1, (r, len(m))
        s = re.sub(r"^const %s_DEFAULT: bool = (true|false).*$" % r.upper(),
                   "const %s_DEFAULT: bool = %s  # Run 54 lead: %s" % (r.upper(), "true" if mode == "on" else "false", why.replace("\\", "/")), s, count=1, flags=re.M)
    m17 = re.search(r", 17: \{([^}]*)\}", s)
    cur = [e.strip() for e in m17.group(1).split(", &") if e.strip()] if m17 else []
    ids = [re.match(r'&?"(\w+)"', e if e.startswith("&") else "&" + e).group(1) for e in cur]
    for r in rows:
        if mode == "on" and r not in ids:
            ids.append(r)
        if mode == "off" and r in ids:
            ids.remove(r)
    entry = ", 17: {%s}" % ", ".join('&"%s": [false, true]' % i for i in ids) if ids else ""
    if m17:
        assert s.count(m17.group(0)) == 1
        s = s.replace(m17.group(0), entry)
    else:
        tail = '&"r53_world_anim": [false, true]}}'
        assert s.count(tail) == 1
        s = s.replace(tail, '&"r53_world_anim": [false, true]}%s}' % entry)
    old = re.findall(r"^const SAVE_VERSION: int = (\d+)  # ", s, re.M)
    assert len(old) == 1
    if old[0] == "16" and ids:
        s = s.replace("const SAVE_VERSION: int = 16  # ", "const SAVE_VERSION: int = 17  # Run 54: 17 = the R54 rows the lead turned ON; ", 1)
    F.write_text(s, encoding="utf-8", newline="\n")
    print("flip %s: %s; MIGRATIONS[17] = %s" % (mode, ", ".join(rows), ids))
    return 0


if __name__ == "__main__":
    sys.exit(main())
