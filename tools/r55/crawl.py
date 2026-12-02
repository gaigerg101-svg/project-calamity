#!/usr/bin/env python3
"""Run 55 lead (from tools/r54/crawl.py): the baseline bug crawl (brief step 0 item 9). One observed lean walk per beat, one after the other, in ONE slot.

  python tools/r55/crawl.py --root=C:/Users/gaige/calamity-demo-3-ci --tag=crawl --beats=forest_edge,deep_mid,... [--max=240] [--f2.<row>=on ...]
Runs <root>/tools/r55/walk_audit.py per beat (never desire_*: GG, Run 29), copies each beat's audit_report.txt, summary and walk_log.json to
<main>/proofs/r55/crawl/<tag>/<beat>/ and writes <main>/proofs/r55/crawl/<tag>/CRAWL.txt (one block per beat). Start it detached (it passes 10 min).
"""
from __future__ import annotations

import os
import shutil
import subprocess
import sys
import time
from pathlib import Path

MAIN = Path(__file__).resolve().parents[2]


def main() -> int:
    args = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a and not a.startswith("--f2."))
    root = Path(args.get("root", str(MAIN)))
    tag = args.get("tag", "crawl")
    beats = [b for b in args["beats"].split(",") if b]
    assert not any(b.startswith("desire") for b in beats), "never crawl the Desire fight (GG, Run 29)"
    out = MAIN / "proofs" / "r55" / "crawl" / tag
    out.mkdir(parents=True, exist_ok=True)
    env = dict(os.environ)
    env["CALAMITY_RUN_DIR"] = "r55"
    env["CALAMITY_USER_TAG"] = "calamity-demo-3-r55crawl"
    env["CALAMITY_GODOT_SLOT"] = r"Local\CalamityGodotR55Crawl"
    f2 = [a for a in sys.argv[1:] if a.startswith("--f2.")]
    head = subprocess.run(["git", "rev-parse", "--short=8", "HEAD"], cwd=root, capture_output=True, text=True).stdout.strip()
    summary = out / "CRAWL.txt"
    with summary.open("a", encoding="utf-8", newline="\n") as fh:
        fh.write(f"# crawl {tag} on {root.name}@{head} started {time.strftime('%H:%M:%S')}\n")
    for b in beats:
        build = f"r55{tag}_{b}"
        t0 = time.time()
        cmd = [sys.executable, str(root / "tools" / "r55" / "walk_audit.py"), f"--build={build}", f"--start={b}", "--lean=1",
               f"--max={args.get('max', '240')}", f"--timeout={args.get('timeout', '330')}"] + f2
        try:
            r = subprocess.run(cmd, cwd=root, env=env, capture_output=True, text=True, timeout=int(args.get("timeout", "330")) + 120)
            text, code = r.stdout + "\n" + r.stderr[-2000:], r.returncode
        except subprocess.TimeoutExpired as e:
            text, code = f"TIMEOUT {e}", -9
        src = root / "proofs" / "r55" / "w" / f"{build}_{head}"
        dst = out / b
        dst.mkdir(parents=True, exist_ok=True)
        for name in ("audit_report.txt", "audit.jsonl.summary.json", "walk_log.json", "walk_stdout.txt", "audit.jsonl"):
            if (src / name).exists():
                shutil.copy2(src / name, dst / name)
        (dst / "tool_stdout.txt").write_text(text, encoding="utf-8", newline="\n")
        with summary.open("a", encoding="utf-8", newline="\n") as fh:
            fh.write(f"\n## {b} exit {code} in {time.time() - t0:.0f} s (stills: {src / 'stills'})\n{text[-6000:]}\n")
    with summary.open("a", encoding="utf-8", newline="\n") as fh:
        fh.write(f"\n# CRAWL DONE {time.strftime('%H:%M:%S')}\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
