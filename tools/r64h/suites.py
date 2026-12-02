"""Run 64 H: the lane's suites in ONE gdUnit process (at most 25 suites), silent, through the lane's slot; prints the failure count as a number.

    python tools/r64h/suites.py [suite ...]        (default: the lane's own + the boss suites its files touch)
Log: proofs/r64/h/suites_<n>.log
"""
from __future__ import annotations

import os
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
os.environ.setdefault("CALAMITY_RUN_DIR", "r64")
os.environ.setdefault("CALAMITY_USER_TAG", "calamity-demo-3-r64h")
os.environ.setdefault("CALAMITY_GODOT_SLOT", r"Local\CalamityGodotR64H")
from godot_slot import run_godot  # noqa: E402

DEFAULT = ["r64h_contact_test", "r63h_war_test", "r63h_hex_test", "r63h_kit_test", "r59_h_moves_test", "r59_h_arena_test", "r59_h_end_test",
           "r57_w_arena_test", "r57_w_sealed_test", "r64_off_test"]


def main() -> int:
    suites = sys.argv[1:] or DEFAULT
    args = ["--headless", "--path", str(ROOT), "--audio-driver", "Dummy", "-s", "-d", "--remote-debug", "tcp://127.0.0.1:1", "res://addons/gdUnit4/bin/GdUnitCmdTool.gd"]
    for s in suites:
        args += ["-a", f"res://tests/{s}.gd"]
    args += ["--ignoreHeadlessMode", "-c"]
    r = run_godot(args, timeout_s=1200)
    out = ROOT / "proofs" / "r64" / "h"
    out.mkdir(parents=True, exist_ok=True)
    n = len(list(out.glob("suites_*.log"))) + 1
    text = r.stdout or ""  # stdout AND stderr together (godot_slot)
    (out / f"suites_{n}.log").write_text(text, encoding="utf-8")
    clean = re.sub(r"\x1b\[[0-9;]*m", "", text)
    m = re.findall(r"Overall Summary:\s*(\d+) test cases\s*\|\s*(\d+) errors\s*\|\s*(\d+) failures\s*\|\s*(\d+) flaky\s*\|\s*(\d+) skipped\s*\|\s*(\d+) orphans", clean)
    errs = clean.count("SCRIPT ERROR") + clean.count("Parse Error")
    if m:
        cases, e, f, _fl, sk, orph = (int(x) for x in m[-1])
        print(f"R64H SUITES {len(suites)} suites: {cases} cases, {e} errors, {f} failures, {sk} skipped, {orph} orphans, script_errors={errs}, timed_out={r.timed_out} log=proofs/r64/h/suites_{n}.log")
    else:
        print(f"R64H SUITES: NO SUMMARY (timed_out={r.timed_out}, script_errors={errs}) log=proofs/r64/h/suites_{n}.log")
    for ln in clean.splitlines():
        if re.search(r"FAILED|Parse Error|SCRIPT ERROR", ln):
            print("   " + ln.strip()[:240])
    return 0


if __name__ == "__main__":
    sys.exit(main())
