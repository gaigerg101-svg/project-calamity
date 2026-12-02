#!/usr/bin/env python3
"""Run 63 lead (from tools/r62/suites.py): Run 62 lead (from tools/r61/suites.py): gdUnit4 suites through godot_slot. Each argument is one PROCESS; a comma list runs its suites in that order in ONE process
(the gate's shard order matters: seed item 1).  python tools/r63/suites.py r63_off_test r52_w_warm_test,r62_off_test [--timeout=560]
Slot / user folder named after the worktree (main = Lead). Output per process: proofs/r63/suites/<first>.txt; prints the Statistics line + failures.
"""
from __future__ import annotations

import os
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
# Run 63: the lane and slot come from the worktree's name (docs/goal63/LANE_RULES.md, "Where you work"); main and the helpers' trees = lead
_WT_LANE = {"calamity-demo-3-r60b": "k", "calamity-demo-3-r60o": "w", "calamity-demo-3-r60d": "b", "calamity-demo-3-r62h": "h", "calamity-demo-3-r61m": "z",
            "calamity-demo-3-r60f": "g", "calamity-demo-3-r62r": "a", "calamity-demo-3-ci2": "r", "calamity-demo-3-ci3": "s"}
_LANE_SLOT = {"k": "KG", "g": "KG", "w": "WA", "a": "WA", "b": "BH", "h": "BH", "z": "ZR", "r": "ZR", "s": "L"}
_LANE = _WT_LANE.get(ROOT.name, "lead")
os.environ.setdefault("CALAMITY_RUN_DIR", "r63")
os.environ.setdefault("CALAMITY_USER_TAG", "calamity-demo-3-r63" + (_LANE if _LANE != "lead" else "lead"))
os.environ.setdefault("CALAMITY_GODOT_SLOT", "Local\\CalamityGodotR63" + _LANE_SLOT.get(_LANE, "L"))
from godot_slot import run_godot  # noqa: E402


def verdict(plain: str, timed_out: bool) -> tuple[bool, str]:
    """(ok, line). Run 62/63 gate helper: only a whole run's "Overall Summary" with 0 errors and 0 failures is a PASS; a Godot killed by the
    timeout, or one that ended with no Overall Summary (a crash), is FAIL even when the last suite's "Statistics" line was clean."""
    if timed_out or "godot_slot: TIMEOUT" in plain:
        return False, "TIMEOUT (killed; no whole-run summary)"
    overall = [ln.strip() for ln in plain.splitlines() if ln.strip().startswith("Overall Summary")]
    if not overall:
        stat = [ln.strip() for ln in plain.splitlines() if ln.strip().startswith("Statistics:")]
        return False, "no Overall Summary (crash?)" + ("; last suite: " + stat[-1] if stat else "")
    m = re.search(r"\|\s*(\d+) errors\s*\|\s*(\d+) failures", overall[-1])  # lane Q, 18:10: a substring test read "10 failures" as "0 failures"
    return (bool(m) and int(m.group(1)) == 0 and int(m.group(2)) == 0), overall[-1]


def _self_check() -> None:
    clean = "Statistics: 3 test cases | 0 errors | 0 failures | 0 flaky | 0 skipped | 0 orphans | PASSED 1s"
    assert verdict(clean + "\nOverall Summary: 3 test cases | 0 errors | 0 failures | 0 flaky |", False)[0]
    assert not verdict(clean + "\nOverall Summary: 3 test cases | 0 errors | 10 failures | 0 flaky |", False)[0]
    assert not verdict(clean + "\ngodot_slot: TIMEOUT: Godot (pid 1) ran longer than 900s", False)[0]
    assert not verdict(clean, False)[0]  # a crash after a clean suite
    assert not verdict(clean + "\nOverall Summary: 3 test cases | 0 errors | 0 failures |", True)[0]
    print("suites.py self-check: OK")


def main() -> int:
    if sys.argv[1:] == ["--self-check"]:  # python tools/r63/suites.py --self-check (no Godot)
        _self_check()
        return 0
    timeout = 560
    groups = []
    for a in sys.argv[1:]:
        if a.startswith("--timeout="):
            timeout = int(a.split("=", 1)[1])
        else:
            groups.append([s for s in a.split(",") if s])
    out = ROOT / "proofs" / "r63" / "suites"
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
        ok, line = verdict(plain, bool(getattr(rr, "timed_out", False)))
        print(",".join(g), "->", ("PASS " if ok else "FAIL ") + line)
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
