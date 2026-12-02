#!/usr/bin/env python3
"""Run 59 lead (from tools/r58/suites.py): gdUnit4 suites through godot_slot. Each argument is one PROCESS; a comma list runs its suites in that order in ONE process
(the gate's shard order matters: seed item 1).  python tools/r59/suites.py r59_lead_wiring_test r52_w_warm_test,r59_off_test [--timeout=560]
Slot / user folder named after the worktree (main = Lead). Output per process: proofs/r59/suites/<first>.txt; prints the Statistics line + failures.
"""
from __future__ import annotations

import os
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
_LANE = ROOT.name.rsplit("-r59", 1)[1] if "-r59" in ROOT.name else "lead"
os.environ.setdefault("CALAMITY_RUN_DIR", "r59")
os.environ.setdefault("CALAMITY_USER_TAG", "calamity-demo-3-r59" + _LANE)
os.environ.setdefault("CALAMITY_GODOT_SLOT", r"Local\CalamityGodotR59" + _LANE.capitalize())
from godot_slot import run_godot  # noqa: E402


def main() -> int:
    timeout = 560
    groups = []
    for a in sys.argv[1:]:
        if a.startswith("--timeout="):
            timeout = int(a.split("=", 1)[1])
        else:
            groups.append([s for s in a.split(",") if s])
    out = ROOT / "proofs" / "r59" / "suites"
    out.mkdir(parents=True, exist_ok=True)
    bad = 0
    for g in groups:
        cmd = ["--headless", "--path", str(ROOT), "-s", "-d", "--remote-debug", "tcp://127.0.0.1:1", "res://addons/gdUnit4/bin/GdUnitCmdTool.gd"]
        for s in g:
            cmd += ["-a", f"res://tests/{s}.gd"]
        cmd += ["--ignoreHeadlessMode", "-c"]
        rr = run_godot(cmd, timeout_s=timeout)
        plain = re.sub(r"\x1b\[[0-9;]*m", "", rr.stdout)
        (out / f"{g[0]}{'_plus%d' % (len(g) - 1) if len(g) > 1 else ''}.txt").write_text(plain, encoding="utf-8", newline="\n")
        stat = [ln.strip() for ln in plain.splitlines() if ln.strip().startswith("Statistics:") or ln.strip().startswith("Overall Summary")]
        m = re.search(r"\|\s*(\d+) errors\s*\|\s*(\d+) failures", stat[-1]) if stat else None  # lane Q, 18:10: a substring test read "10 failures" as "0 failures"
        ok = bool(m) and int(m.group(1)) == 0 and int(m.group(2)) == 0
        print(",".join(g), "->", ("PASS " if ok else "FAIL ") + (stat[-1] if stat else "no statistics (crash/timeout)"))
        if not ok:
            bad += 1
            n = 0
            for ln in plain.splitlines():
                if ("FAILED" in ln or "Expecting" in ln or "SCRIPT ERROR" in ln or "Parse Error" in ln or "but was" in ln or "changed with" in ln) and n < 24:
                    print("   ", ln.strip()[:260])
                    n += 1
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
