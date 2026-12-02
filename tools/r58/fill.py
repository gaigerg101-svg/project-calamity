#!/usr/bin/env python3
"""Run 58 lead (from tools/r57/fill.py): fill the `{{KEY}}` slots of the wrap's files from one JSON of values (a value may be a file path prefixed with @).
  python tools/r58/fill.py <values.json> <file> [<file> ...]
A key missing from the JSON is left as it is and listed; nothing else in a file is touched."""
from __future__ import annotations

import json
import re
import sys
from pathlib import Path


def main() -> int:
    vals = json.loads(Path(sys.argv[1]).read_text(encoding="utf-8"))
    for k, v in list(vals.items()):
        if isinstance(v, str) and v.startswith("@"):
            vals[k] = Path(v[1:]).read_text(encoding="utf-8").rstrip("\n")
    for f in sys.argv[2:]:
        p = Path(f)
        s = p.read_text(encoding="utf-8")
        keys = sorted(set(re.findall(r"\{\{([A-Z0-9_]+)\}\}", s)))
        done = []
        for k in keys:
            if k in vals:
                s = s.replace("{{%s}}" % k, str(vals[k]))
                done.append(k)
        p.write_text(s, encoding="utf-8", newline="\n")
        left = sorted(set(re.findall(r"\{\{([A-Z0-9_]+)\}\}", s)))
        print(f"{p.name}: filled {len(done)} ({', '.join(done)}); left: {left or 'none'}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
