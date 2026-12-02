#!/usr/bin/env python3
"""Run 59 lane H: ONE command for the grey box's soak at Cairnspire: N fights in a row (odd = kill, even = spare), the hero invulnerable,
DAMAGE x10, through godot_slot (own slot / user folder from the worktree name). Writes the log to proofs/r59/h/soak_<n>.log and prints:
  SOAK PASS|FAIL fights=<n> ended=<n> script_errors=<n> results=<...>
  python tools/r59h/soak.py [--fights=10] [--damage=10] [--timeout=560]
PASS = every fight ended (killed or spared as asked) and 0 SCRIPT ERROR / Parse Error lines.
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
    fights, damage, timeout = 10, 10, 560
    for a in sys.argv[1:]:
        if a.startswith("--fights="):
            fights = int(a.split("=", 1)[1])
        elif a.startswith("--damage="):
            damage = int(a.split("=", 1)[1])
        elif a.startswith("--timeout="):
            timeout = int(a.split("=", 1)[1])
    args = ["--path", str(ROOT), "--resolution", "640x360", "--windowed", "--fixed-fps", "60", "--audio-driver", "Dummy",
            "res://tools/r59h/soak.tscn", "--", "--fights=%d" % fights, "--damage=%d" % damage]
    r = run_godot(args, timeout_s=timeout)
    out = ROOT / "proofs" / "r59" / "h"
    out.mkdir(parents=True, exist_ok=True)
    log = out / ("soak_%d.log" % fights)
    log.write_text(r.stdout or "", encoding="utf-8")
    text = r.stdout or ""
    errs = len(re.findall(r"SCRIPT ERROR|Parse Error", text))
    lines = [ln for ln in text.splitlines() if ln.startswith("R59H SOAK fight")]
    ended = 0
    for ln in lines:
        print(ln)
        m = re.search(r": (\w+) in [\d.]+ s \(want (\w+)\)", ln)
        if m and m.group(1) == m.group(2):
            ended += 1
    summary = [ln for ln in text.splitlines() if ln.startswith("R59H SOAK DONE")]
    ok = errs == 0 and ended == fights and bool(summary) and not r.timed_out
    print("SOAK %s fights=%d ended=%d script_errors=%d %s (log %s)" % ("PASS" if ok else "FAIL", fights, ended, errs, summary[0] if summary else "no summary", log))
    if errs:
        for ln in text.splitlines():
            if "SCRIPT ERROR" in ln or "Parse Error" in ln:
                print("  " + ln[:200])
                break
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
