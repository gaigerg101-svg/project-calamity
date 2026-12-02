"""Run 47 lane F: run gdUnit suites through the slot, print the statistics line and the failing lines.
  python tools/r47f/run_suite.py <suite_name> [<suite_name> ...] [--timeout=600]
Needs CALAMITY_RUN_DIR / CALAMITY_GODOT_SLOT in the environment (the lane's own slot)."""
from __future__ import annotations

import os
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
FIXED = "--no-fixed" not in sys.argv  # Run 47: --fixed-fps 60 makes tweens and timers deterministic (the golden needs it)
sys.path.insert(0, str(ROOT / "tools"))


def run_suite(s: str, timeout_s: int = 600) -> tuple[bool, str, list[str]]:
    from godot_slot import run_godot  # noqa: E402
    if FIXED:
        os.environ["CALAMITY_FIXED_FPS"] = "1"  # r47_f_golden_test runs only under --fixed-fps 60
    rr = run_godot(["--headless", "--path", str(ROOT)] + (["--fixed-fps", "60"] if FIXED else []) + ["-s", "-d", "--remote-debug", "tcp://127.0.0.1:1",
                    "res://addons/gdUnit4/bin/GdUnitCmdTool.gd", "-a", f"res://tests/{s}.gd", "--ignoreHeadlessMode", "-c"], timeout_s=timeout_s)
    plain = re.sub(r"\x1b\[[0-9;]*m", "", rr.stdout)
    stat = [ln.strip() for ln in plain.splitlines() if ln.strip().startswith("Statistics:")]
    st = stat[-1] if stat else "no statistics (crash/timeout)"
    ok = rr.returncode == 0 and "| 0 errors | 0 failures" in st
    pl = plain.splitlines()
    bad: list[str] = []
    for k, ln in enumerate(pl):
        if "FAILED" in ln or "SCRIPT ERROR" in ln or "Parse Error" in ln:
            bad.append(ln.strip())
            bad += [x.strip() for x in pl[k + 1:k + 6] if x.strip() and "Statistics" not in x]  # the assertion's own lines (the message, expected, actual)
    bad = bad[:30]
    return ok, st, bad


def main() -> int:
    names = [a for a in sys.argv[1:] if not a.startswith("--")]
    args = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
    code = 0
    for s in names:
        ok, st, bad = run_suite(s, int(args.get("timeout", "600")))
        print(f"suite {s}: {'PASS' if ok else 'FAIL'} ({st})")
        for b in bad:
            print("   ", b)
        code |= 0 if ok else 1
    return code


if __name__ == "__main__":
    sys.exit(main())
