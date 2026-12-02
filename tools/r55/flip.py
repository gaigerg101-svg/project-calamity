#!/usr/bin/env python3
"""Run 55 lead (from tools/r54/flip.py): flip R55 rows ON or OFF by default, with MIGRATIONS[18] and SAVE_VERSION 18 kept in step (tests/r55_lead_migration_test.gd).

  python tools/r55/flip.py on r55_attack_sets r55_enemy_anim "<why: the look, the walks>"
  python tools/r55/flip.py off r55_attack_sets "<why>"
One site per replace (asserted). R55 WORLD ART and R55 BEGIN never flip here (a new look merges OFF until it passes the lead's eye beside the last build GG saw; BEGIN = the showcase).
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
F = ROOT / "game" / "ui" / "menus" / "f2_tunables.gd"
NEVER = {"r55_world_art", "r55_begin"}


def main() -> int:
    mode, rows, why = sys.argv[1], [a for a in sys.argv[2:-1]], sys.argv[-1]
    assert mode in ("on", "off") and rows and not (set(rows) & NEVER), "usage: flip.py on|off <row...> \"<why>\""
    s = F.read_text(encoding="utf-8")
    for r in rows:
        m = re.findall(r"^const %s_DEFAULT: bool = (true|false).*$" % r.upper(), s, re.M)
        assert len(m) == 1, (r, len(m))
        s = re.sub(r"^const %s_DEFAULT: bool = (true|false).*$" % r.upper(),
                   "const %s_DEFAULT: bool = %s  # Run 55 lead: %s" % (r.upper(), "true" if mode == "on" else "false", why.replace("\\", "/")), s, count=1, flags=re.M)
    m18 = re.search(r", 18: \{([^}]*)\}", s)
    cur = [e.strip() for e in m18.group(1).split(", &") if e.strip()] if m18 else []
    ids = [re.match(r'&?"(\w+)"', e if e.startswith("&") else "&" + e).group(1) for e in cur]
    for r in rows:
        if mode == "on" and r not in ids:
            ids.append(r)
        if mode == "off" and r in ids:
            ids.remove(r)
    entry = ", 18: {%s}" % ", ".join('&"%s": [false, true]' % i for i in ids) if ids else ""
    if m18:
        assert s.count(m18.group(0)) == 1
        s = s.replace(m18.group(0), entry)
    else:
        tail = '&"r54_enemies": [false, true]}}'
        assert s.count(tail) == 1
        s = s.replace(tail, '&"r54_enemies": [false, true]}%s}' % entry)
    old = re.findall(r"^const SAVE_VERSION: int = (\d+)  # ", s, re.M)
    assert len(old) == 1
    if old[0] == "17" and ids:
        s = s.replace("const SAVE_VERSION: int = 17  # ", "const SAVE_VERSION: int = 18  # Run 55: 18 = the R55 rows the lead turned ON; ", 1)
    F.write_text(s, encoding="utf-8", newline="\n")
    print("flip %s: %s; MIGRATIONS[18] = %s" % (mode, ", ".join(rows), ids))
    return 0


if __name__ == "__main__":
    sys.exit(main())
