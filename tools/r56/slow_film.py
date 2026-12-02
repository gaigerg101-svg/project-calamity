#!/usr/bin/env python3
"""Run 56 lead: the SLOW film: a reader-paced walk (every line read at a person's pace, never skipped) from the title to the Forest's first
shrine, a still every --still_ticks ticks, in a spare worktree with its own slot and user folder (it runs beside the BEGIN walk). It is the
input of the two meters (ANSWERS 7): the blind reader's grids are cut from its stills; it is never looked at frame by frame.

  python tools/r56/slow_film.py --root=C:/Users/gaige/calamity-demo-3-ci2 --tag=r56slow [--steps=import,probe,film]
        [--rows=r56_tutorial,r56_backgrounds] [--stop_at=forest:s4] [--still_ticks=30] [--max=1700] [--timeout=900] [--slot=Slow]
        [--story_from=<step>] [--novice=1]
import = --headless --import (after a checkout); probe = the same walk with --nocap=1 (confirms the stop context and the wall time, no
pictures); film = the walk with its stills. Writes <main>/proofs/r56/slow/<tag>.txt (one line per step) and <tag>_<step>.log; the stills land
in <root>/proofs/r56/walk_<tag>_<hash>/stills/. Start it detached (no argument with a space: CLAUDE.md Run 55 lesson 2).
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
    tag = args.get("tag", "r56slow")
    rows = [r for r in args.get("rows", "").split(",") if r]
    slot = args.get("slot", "Slow")
    out = MAIN / "proofs" / "r56" / "slow"
    out.mkdir(parents=True, exist_ok=True)
    env = dict(os.environ)
    env["CALAMITY_RUN_DIR"] = "r56"
    env["CALAMITY_USER_TAG"] = "calamity-demo-3-r56" + slot.lower()
    env["CALAMITY_GODOT_SLOT"] = r"Local\CalamityGodotR56" + slot
    head = subprocess.run(["git", "rev-parse", "--short=8", "HEAD"], cwd=root, capture_output=True, text=True).stdout.strip()
    summary = out / f"{tag}.txt"
    with summary.open("a", encoding="utf-8", newline="\n") as fh:
        fh.write(f"# {tag} on {root.name}@{head} rows ON: {', '.join(rows) or '(defaults)'} started {time.strftime('%H:%M:%S')}\n")
    walk = [sys.executable, str(root / "tools" / "bots" / "walkthrough.py"), "--reader=1", "--class=sword",
            f"--still_ticks={args.get('still_ticks', '30')}", f"--stop_at={args.get('stop_at', 'forest:s4')}",
            f"--max={args.get('max', '1700')}", f"--timeout={args.get('timeout', '900')}"]
    if args.get("story_from"):
        walk.append(f"--story_from={args['story_from']}")
    if args.get("novice") == "1":
        walk.append("--novice=1")
    walk += [f"--f2.{r}=on" for r in rows]
    for step in [x for x in args.get("steps", "import,probe,film").split(",") if x]:
        t0 = time.time()
        if step == "import":
            (root / "proofs").mkdir(exist_ok=True)
            (root / "proofs" / ".gdignore").touch()
            cmd = [sys.executable, str(root / "tools" / "godot_slot.py"), "--timeout", "600", "--", "--headless", "--path", str(root), "--import"]
        elif step == "probe":
            cmd = walk + [f"--build={tag}probe", "--nocap=1"]
        else:
            cmd = walk + [f"--build={tag}"]
        try:
            r = subprocess.run(cmd, cwd=root, env=env, capture_output=True, text=True, encoding="utf-8", errors="replace",
                               timeout=int(args.get("timeout", "900")) + 200)
            text, code = (r.stdout or "") + "\n" + (r.stderr or "")[-3000:], r.returncode
        except subprocess.TimeoutExpired as e:
            text, code = f"TIMEOUT {e}", -9
        (out / f"{tag}_{step}.log").write_text(text, encoding="utf-8", newline="\n")
        res = [ln for ln in text.splitlines() if ln.startswith("RESULT") or "SCRIPT ERROR" in ln or "Parse Error" in ln or "stop_at:" in ln]
        with summary.open("a", encoding="utf-8", newline="\n") as fh:
            fh.write(f"{step}: exit {code} in {time.time() - t0:.0f} s; {' | '.join(res[-4:])[:700] if res else 'no RESULT line'}\n")
    with summary.open("a", encoding="utf-8", newline="\n") as fh:
        fh.write(f"# DONE {time.strftime('%H:%M:%S')}\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
