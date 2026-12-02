#!/usr/bin/env python3
"""Run 60 lane B: ONE command for a balance reading of the final boss at Cairnspire (tools/r60b/boss_balance.tscn) through godot_slot, headless,
REAL damage (the stage asserts it), the row as given. Writes proofs/r60/b/balance/<tag>_s<seed>.log and prints the summary line.
  python tools/r60b/balance.py --fights=6 --seed=1 [--hp=5] [--xp=0] [--boss_hp=N] [--rows_off=r59_final_boss] [--tag=name] [--timeout=590]
  python tools/r60b/balance.py --read24 [--tag=name] ...      four seeds (1, 7, 13, 19) x 6 fights, one process each, then tools/r60b/sum24.py
"""
from __future__ import annotations

import os
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
os.environ.setdefault("CALAMITY_RUN_DIR", "r60")
os.environ.setdefault("CALAMITY_USER_TAG", "calamity-demo-3-r60b")
os.environ.setdefault("CALAMITY_GODOT_SLOT", r"Local\CalamityGodotR60B")
from godot_slot import run_godot  # noqa: E402


def one(seed: int, passthru: list[str], tag: str, timeout: int) -> Path:
    args = ["--headless", "--path", str(ROOT), "--fixed-fps", "60", "--audio-driver", "Dummy", "res://tools/r60b/boss_balance.tscn", "--", f"--seed={seed}"] + passthru
    r = run_godot(args, timeout_s=timeout)
    out = ROOT / "proofs" / os.environ.get("CALAMITY_RUN_DIR", "r60") / "b" / "balance"  # Run 61 B: the run's own folder
    out.mkdir(parents=True, exist_ok=True)
    log = out / f"{tag}_s{seed}.log"
    log.write_text(r.stdout or "", encoding="utf-8")
    text = r.stdout or ""
    errs = len(re.findall(r"SCRIPT ERROR|Parse Error", text))
    summ = [ln for ln in text.splitlines() if ln.startswith("R60B BOSSES")]
    print(f"seed {seed}: script_errors={errs} timed_out={r.timed_out} log={log}")
    print("  " + (summ[0] if summ else "NO SUMMARY"))
    if errs:
        for ln in text.splitlines():
            if "SCRIPT ERROR" in ln or "Parse Error" in ln:
                print("  " + ln[:240])
                break
    return log


def main() -> int:
    timeout = 590
    tag = "read"
    seeds = None
    passthru = []
    read24 = False
    for a in sys.argv[1:]:
        if a.startswith("--timeout="):
            timeout = int(a.split("=", 1)[1])
        elif a.startswith("--tag="):
            tag = a.split("=", 1)[1]
        elif a.startswith("--seed="):
            seeds = [int(a.split("=", 1)[1])]
        elif a == "--read24":
            read24 = True
        else:
            passthru.append(a)
    if read24:
        seeds = [1, 7, 13, 19]
        if not any(p.startswith("--fights=") for p in passthru):
            passthru.append("--fights=6")
    logs = [one(s, passthru, tag, timeout) for s in (seeds or [1])]
    if len(logs) > 1:
        subprocess.run([sys.executable, str(ROOT / "tools" / "r60b" / "sum24.py")] + [str(p) for p in logs])
    return 0


if __name__ == "__main__":
    sys.exit(main())
