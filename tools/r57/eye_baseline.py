#!/usr/bin/env python3
"""Run 57 lead (step 0.9): the Warden's Eye baselines in a spare worktree (never main, never -ci: the Stop hook wipes it), one after the
other in ONE slot of its own: import, a --nocap probe of the walk from W5 EYE APPROACH, the Eye filmed per tick in game at x10 (as every
walk), the same film at x1 (so its moves show: the walk's bot is in god mode), then the Eye's own balance stage at real damage.

  python tools/r57/eye_baseline.py --root=C:/Users/gaige/calamity-demo-3-ci3 [--steps=import,probe,film10,film1,balance] [--fights=8]
Writes <main>/proofs/r57/baseline/eye.txt (one line per step) and eye_<step>.log. Start it detached. Every capture is capped at 5 minutes
of wall time (CLAUDE.md Run 19 lesson 1). The stills land in <root>/proofs/r57/walk_r57eye*_<hash>/stills/.
"""
from __future__ import annotations

import os
import subprocess
import sys
import time
from pathlib import Path

MAIN = Path(__file__).resolve().parents[2]


def main() -> int:
    args = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
    root = Path(args["root"])
    steps = [s for s in args.get("steps", "import,probe,film10,film1,balance").split(",") if s]
    fights = args.get("fights", "8")
    out = MAIN / "proofs" / "r57" / "baseline"
    out.mkdir(parents=True, exist_ok=True)
    env = dict(os.environ)
    env["CALAMITY_RUN_DIR"] = "r57"
    env["CALAMITY_USER_TAG"] = "calamity-demo-3-r57eye"
    env["CALAMITY_GODOT_SLOT"] = r"Local\CalamityGodotR57Eye"
    py = sys.executable
    walk = str(root / "tools" / "bots" / "walkthrough.py")
    slot = str(root / "tools" / "godot_slot.py")
    cmds = {
        "import": [py, slot, "--timeout", "600", "--", "--headless", "--path", str(root), "--import"],
        "probe": [py, walk, "--build=r57eyeprobe", "--start=wasteland_eye", "--nocap=1", "--lean=1", "--class=sword", "--max=150", "--timeout=280"],
        "film10": [py, walk, "--build=r57eye", "--start=wasteland_eye", "--still_ticks=1", "--lean=1", "--class=sword", "--max=120", "--timeout=300"],
        "film1": [py, walk, "--build=r57eyex1", "--start=wasteland_eye", "--dmg=1", "--still_ticks=1", "--lean=1", "--class=sword", "--max=150", "--timeout=300"],
        "balance": [py, slot, "--timeout", "1500", "--", "--headless", "--fixed-fps", "60", "--path", str(root), "res://tools/r42e/eye_balance.tscn", "--", f"--fights={fights}"],
    }
    head = subprocess.run(["git", "rev-parse", "--short=8", "HEAD"], cwd=root, capture_output=True, text=True).stdout.strip()
    summary = out / "eye.txt"
    with summary.open("a", encoding="utf-8", newline="\n") as fh:
        fh.write(f"# the Eye's baseline on {root.name}@{head} steps {','.join(steps)} started {time.strftime('%H:%M:%S')}\n")
    for s in steps:
        t0 = time.time()
        if s == "import":
            (root / "proofs").mkdir(exist_ok=True)
            (root / "proofs" / ".gdignore").touch()
        try:
            r = subprocess.run(cmds[s], cwd=root, env=env, capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=1600)
            text, code = (r.stdout or "") + "\n" + (r.stderr or "")[-4000:], r.returncode
        except subprocess.TimeoutExpired as e:
            text, code = f"TIMEOUT {e}", -9
        (out / f"eye_{s}.log").write_text(text, encoding="utf-8", newline="\n")
        keep = [ln for ln in text.splitlines() if ln.startswith("RESULT") or "SCRIPT ERROR" in ln or "Parse Error" in ln or "ASSIST" in ln or ln.startswith("R42E EYES")]
        with summary.open("a", encoding="utf-8", newline="\n") as fh:
            fh.write(f"{s}: exit {code} in {time.time() - t0:.0f} s; {' | '.join(keep[-6:])[:900] if keep else 'no RESULT line'}\n")
    with summary.open("a", encoding="utf-8", newline="\n") as fh:
        fh.write(f"# DONE {time.strftime('%H:%M:%S')}\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
