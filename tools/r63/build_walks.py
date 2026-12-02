#!/usr/bin/env python3
"""Run 63 lead (from tools/r62/build_walks.py): Run 62 lead (from tools/r61/build_walks.py): a build's walks, one after the other in ONE slot, in the worktree given (never main: no merge may land under a walk).

  python tools/r63/build_walks.py --root=C:/Users/gaige/calamity-demo-3-ci2 --tag=b1 --walks=import,boss,eye,begin,hall,den,trials [--rows=r63_grades,r63_profile] [--slot=Walk]
import = --headless --import (after a checkout); begin = the whole BEGIN walk (title to the Hall's gate, ~19 min); hall = --start=desire_1 (stops at the gate:
GG, Run 29); den = --start=snow_s6; trials = --start=trials;
boss = --start=wasteland_eye with --f2.r57_boss=on (the new fight); eye = the same start with --f2.r57_boss=off (the old fight beside it). Every walk lean, at DAMAGE x10, with --f2.<row>=on for each row in --rows.
Writes <main>/proofs/r63/walks/<tag>.txt (one RESULT line per walk) and <tag>_<walk>.log. Start it detached.
"""
from __future__ import annotations

import os
import subprocess
import sys
import time
from pathlib import Path

MAIN = Path(__file__).resolve().parents[2]
WALKS = {"begin": ["--max=1700", "--timeout=1850"], "hall": ["--start=desire_1", "--max=120", "--timeout=300"],
         "den": ["--start=snow_s6", "--max=280", "--timeout=420"], "trials": ["--start=trials", "--max=560", "--timeout=590"],
         "forest_boss": ["--start=sapheart", "--max=300", "--timeout=420"],
         "boss": ["--start=wasteland_eye", "--max=300", "--timeout=420", "--f2.r57_boss=on"],
         "eye": ["--start=wasteland_eye", "--max=300", "--timeout=420", "--f2.r57_boss=off"]}


def main() -> int:
    args = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
    root = Path(args["root"])
    tag = args.get("tag", "b1")
    rows = [r for r in args.get("rows", "").split(",") if r]
    out = MAIN / "proofs" / "r63" / "walks"
    out.mkdir(parents=True, exist_ok=True)
    env = dict(os.environ)
    env["CALAMITY_RUN_DIR"] = "r63"
    env["CALAMITY_USER_TAG"] = "calamity-demo-3-r63" + args.get("slot", "walk").lower()
    env["CALAMITY_GODOT_SLOT"] = r"Local\CalamityGodotR63" + args.get("slot", "Walk")
    head = subprocess.run(["git", "rev-parse", "--short=8", "HEAD"], cwd=root, capture_output=True, text=True).stdout.strip()
    summary = out / f"{tag}.txt"
    with summary.open("a", encoding="utf-8", newline="\n") as fh:
        fh.write(f"# {tag} on {root.name}@{head} rows ON: {', '.join(rows) or '(defaults)'} started {time.strftime('%H:%M:%S')}\n")
    for w in [x for x in args.get("walks", "begin").split(",") if x]:
        t0 = time.time()
        if w == "import":
            (root / "proofs").mkdir(exist_ok=True)
            (root / "proofs" / ".gdignore").touch()
            cmd = [sys.executable, str(root / "tools" / "godot_slot.py"), "--timeout", "600", "--", "--headless", "--path", str(root), "--import"]
        else:
            cmd = [sys.executable, str(root / "tools" / "bots" / "walkthrough.py"), f"--build={tag}{'' if w == 'begin' else w}", "--lean=1", "--class=sword"] + WALKS[w] + [f"--f2.{r}=on" for r in rows if not (w in ("boss", "eye") and r == "r57_boss")]  # Run 57: boss / eye set r57_boss themselves
        try:
            r = subprocess.run(cmd, cwd=root, env=env, capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=2100)
            text, code = (r.stdout or "") + "\n" + (r.stderr or "")[-3000:], r.returncode
        except subprocess.TimeoutExpired as e:
            text, code = f"TIMEOUT {e}", -9
        (out / f"{tag}_{w}.log").write_text(text, encoding="utf-8", newline="\n")
        res = [ln for ln in text.splitlines() if ln.startswith("RESULT") or "SCRIPT ERROR" in ln or "Parse Error" in ln]
        with summary.open("a", encoding="utf-8", newline="\n") as fh:
            fh.write(f"{w}: exit {code} in {time.time() - t0:.0f} s; {' | '.join(res[-4:])[:600] if res else 'no RESULT line'}\n")
    with summary.open("a", encoding="utf-8", newline="\n") as fh:
        fh.write(f"# DONE {time.strftime('%H:%M:%S')}\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
