#!/usr/bin/env python3
"""Run 08 B2: list the F2 rows whose DEFAULT changed between two git revisions.

Use it before bumping F2Tunables.SAVE_VERSION: every row it prints whose old default a saved file may still pin goes into
F2Tunables.MIGRATIONS (old default -> new default). Files saved since Run 08 also carry the defaults they were saved with,
so later default changes migrate on their own; this tool is for checking, and for old files.

  python tools/f2_defaults_diff.py v3-r6-final HEAD
Only literal ids (&"name") and literal defaults (numbers, true / false) are compared; anything else is reported as "?".
"""
from __future__ import annotations

import re
import subprocess
import sys

CALL = re.compile(r"F2Tunables\.add_(toggle|number)\(")


def _git(*args: str) -> str:
    return subprocess.run(["git", *args], capture_output=True, text=True, encoding="utf-8", check=True).stdout


def _split_args(text: str, start: int) -> list[str]:
    """Top-level comma split of the call whose '(' is at text[start - 1]."""
    depth, i, cur, out, quote = 0, start, [], [], ""
    while i < len(text):
        c = text[i]
        if quote:
            cur.append(c)
            if c == "\\":
                cur.append(text[i + 1])
                i += 1
            elif c == quote:
                quote = ""
        elif c in "\"'":
            quote = c
            cur.append(c)
        elif c in "([{":
            depth += 1
            cur.append(c)
        elif c in ")]}":
            if depth == 0:
                out.append("".join(cur).strip())
                return out
            depth -= 1
            cur.append(c)
        elif c == "," and depth == 0:
            out.append("".join(cur).strip())
            cur = []
        else:
            cur.append(c)
        i += 1
    return out


def defaults_at(rev: str) -> dict[str, str]:
    files = [f for f in _git("ls-tree", "-r", "--name-only", rev, "game").splitlines() if f.endswith(".gd")]
    out: dict[str, str] = {}
    for f in files:
        text = _git("show", f"{rev}:{f}")
        for m in CALL.finditer(text):
            args = _split_args(text, m.end())
            idx = 4 if m.group(1) == "toggle" else 7
            if len(args) <= idx:
                continue
            mid = re.fullmatch(r'&"([A-Za-z0-9_]+)"', args[1])
            if not mid:
                continue
            d = args[idx]
            out[mid.group(1)] = d if re.fullmatch(r"-?[0-9.]+|true|false", d) else "?"
    return out


def main() -> int:
    old_rev, new_rev = (sys.argv[1:3] + ["v3-r6-final", "HEAD"])[:2] if len(sys.argv) >= 3 else ("v3-r6-final", "HEAD")
    old, new = defaults_at(old_rev), defaults_at(new_rev)
    changed = [(k, old[k], new[k]) for k in sorted(old.keys() & new.keys()) if old[k] != new[k]]
    print(f"F2 rows {old_rev} -> {new_rev}: {len(old)} -> {len(new)} rows, {len(changed)} default(s) changed")
    for k, a, b in changed:
        print(f"  {k}: {a} -> {b}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
