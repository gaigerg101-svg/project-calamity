"""Run 64 R: every literal res:// file path in data/, game/, rooms/ (json, gd, tscn, tres) that is missing from a checkout (the build's tree):
a build from a worktree lacks main's untracked files, so a referenced file that only exists untracked in main would be missing in the exe.
  python tools/r64r/res_refs.py [<checkout>]      (prints MISSING lines and a count; paths with % or { } formats are skipped)
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).resolve().parents[2]
PAT = re.compile(r"res://[A-Za-z0-9_./\-]+\.(?:gdshader|png|wav|mp3|ogg|tscn|tres|gd|json|ttf|otf|webp|svg|res)(?![A-Za-z0-9_])")
missing: dict[str, str] = {}
n = 0
for d in ("data", "game", "rooms"):
    for p in (ROOT / d).rglob("*"):
        if p.suffix not in (".json", ".gd", ".tscn", ".tres") or not p.is_file():
            continue
        for m in PAT.finditer(p.read_text(encoding="utf-8", errors="replace")):
            n += 1
            rel = m.group(0)[len("res://"):]
            if not (ROOT / rel).exists():
                missing.setdefault(m.group(0), str(p.relative_to(ROOT)))
for k, v in sorted(missing.items()):
    print("MISSING", k, "in", v)
print(f"refs={n} missing={len(missing)} root={ROOT}")
