#!/usr/bin/env python3
"""Run 55 lead (from tools/r54/sweep.py): a suite sweep in a spare worktree with the shipped defaults (rows ON), detached.
  python tools/r55/sweep.py --root=C:/Users/gaige/calamity-demo-3-ci2 --list=<file: one comma group per line> --tag=2
Checks the worktree out at main's HEAD, imports, runs each group as one process through <root>/tools/r55/suites.py; writes
<main>/proofs/r55/sweep_<tag>_result.txt (one line per group + its failing lines) and ends with DONE."""
from __future__ import annotations

import os
import subprocess
import sys
import time
from pathlib import Path

MAIN = Path(__file__).resolve().parents[2]


def main() -> int:
    args = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
    root, tag = Path(args["root"]), args["tag"]
    env = dict(os.environ)
    env["CALAMITY_RUN_DIR"] = "r55"
    env["CALAMITY_USER_TAG"] = "calamity-demo-3-r55sweep" + tag
    env["CALAMITY_GODOT_SLOT"] = r"Local\CalamityGodotR55Sweep" + tag
    out = MAIN / "proofs" / "r55" / f"sweep_{tag}_result.txt"
    head = subprocess.run(["git", "-C", str(MAIN), "rev-parse", "HEAD"], capture_output=True, text=True).stdout.strip()
    co = subprocess.run(["git", "-C", str(root), "checkout", "-q", "--detach", "-f", head], capture_output=True, text=True)  # Run 55 lead (02:50): -f: a test-written tracked file in the spare worktree blocked the checkout and a whole sweep ran on the old commit
    at = subprocess.run(["git", "-C", str(root), "rev-parse", "HEAD"], capture_output=True, text=True).stdout.strip()
    if at != head:
        print(f"SWEEP ABORT: {root.name} is at {at[:9]}, main is {head[:9]} (checkout exit {co.returncode}: {co.stderr.strip()[:200]})")
        return 2
    (root / "proofs").mkdir(exist_ok=True)
    (root / "proofs" / ".gdignore").touch()
    imp = subprocess.run([sys.executable, str(root / "tools" / "godot_slot.py"), "--timeout", "600", "--", "--headless", "--path", str(root), "--import"],
                         cwd=root, env=env, capture_output=True, text=True, encoding="utf-8", errors="replace")
    errs = [ln for ln in (imp.stdout or "").splitlines() if "SCRIPT ERROR" in ln or "Parse Error" in ln]
    with out.open("w", encoding="utf-8", newline="\n") as fh:
        fh.write(f"# sweep {tag} on {root.name}@{head[:9]} checkout {co.returncode} import {imp.returncode} ({len(errs)} script errors) {time.strftime('%H:%M:%S')}\n")
    for g in [ln.strip() for ln in Path(args["list"]).read_text(encoding="utf-8").splitlines() if ln.strip()]:
        try:
            r = subprocess.run([sys.executable, str(root / "tools" / "r55" / "suites.py"), g, "--timeout=560"], cwd=root, env=env, capture_output=True, text=True,
                               encoding="utf-8", errors="replace", timeout=700)
            text = (r.stdout or "").strip()
        except subprocess.TimeoutExpired:
            text = g + " -> FAIL (timeout 700 s)"
        with out.open("a", encoding="utf-8", newline="\n") as fh:
            fh.write(text + "\n")
    with out.open("a", encoding="utf-8", newline="\n") as fh:
        fh.write(f"# DONE {time.strftime('%H:%M:%S')}\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
