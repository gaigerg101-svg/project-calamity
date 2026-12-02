"""Run 44 lead: the .import lint (Run 43 LEARNED 10).

A PNG under the shipped art folders must be tracked in git WITH its `.import`, or a clean checkout
(the -ci gate worktrees, a fresh clone) loads it as null. Reads `git ls-files -z` (the index: what a
commit ships) and fails on any tracked PNG under SCOPES with no tracked `<png>.import` beside it.

    python tools/r44/import_lint.py [--root <repo>] [--quiet]
Exit 0 = green, 1 = red (each missing .import printed).
"""
from __future__ import annotations

import argparse
import subprocess
import sys

SCOPES = ("art/arenas/", "assets/enemies/", "assets/bosses/", "assets/fx/")


def missing_imports(root: str) -> tuple[int, list[str]]:
    out = subprocess.run(["git", "-C", root, "ls-files", "-z"], capture_output=True, check=True).stdout
    files = {f for f in out.decode("utf-8", "replace").split("\0") if f}
    ignored = [f[: -len(".gdignore")] for f in files if f.endswith("/.gdignore") or f == ".gdignore"]  # Run 46 lead: Godot never imports under a .gdignore (raw takes)
    pngs = sorted(f for f in files if f.lower().endswith(".png") and f.startswith(SCOPES) and not any(f.startswith(d) for d in ignored if d))
    return len(pngs), [p for p in pngs if p + ".import" not in files]


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--root", default=".")
    ap.add_argument("--quiet", action="store_true")
    a = ap.parse_args()
    n, bad = missing_imports(a.root)
    for b in bad:
        print(f"import_lint: MISSING {b}.import (commit the art WITH its .import)")
    if bad or not a.quiet:
        print(f"import_lint: {n} tracked PNGs under {', '.join(SCOPES)}; {len(bad)} without a tracked .import")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
