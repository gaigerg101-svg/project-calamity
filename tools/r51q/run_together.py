"""Run 51 lane Q: run several gdUnit suites IN ONE Godot process, in the given order, as the sharded gate does (no --fixed-fps unless --fixed).
  python tools/r51q/run_together.py <suite> [<suite> ...] [--timeout=600] [--fixed] [--log=<file>]
Prints the Overall Summary and every FAILED case with its next lines. The full output goes to --log (default: .godot/r51q_together.log).
Needs CALAMITY_RUN_DIR / CALAMITY_GODOT_SLOT / CALAMITY_USER_TAG in the environment (the lane's own slot)."""
from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))


def main() -> int:
    names = [a for a in sys.argv[1:] if not a.startswith("--")]
    args = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
    fixed = "--fixed" in sys.argv
    log = Path(args.get("log", str(ROOT / ".godot" / "r51q_together.log")))
    from godot_slot import run_godot  # noqa: E402
    cmd = ["--headless", "--path", str(ROOT)] + (["--fixed-fps", "60"] if fixed else []) + ["-s", "-d", "--remote-debug", "tcp://127.0.0.1:1",
                                                                                          "res://addons/gdUnit4/bin/GdUnitCmdTool.gd"]
    for s in names:
        cmd += ["-a", f"res://tests/{s}.gd"]
    cmd += ["--ignoreHeadlessMode", "-c"]
    rr = run_godot(cmd, timeout_s=int(args.get("timeout", "600")))
    plain = re.sub(r"\x1b\[[0-9;]*m", "", rr.stdout or "")
    log.parent.mkdir(parents=True, exist_ok=True)
    log.write_text(plain, encoding="utf-8", newline="\n")
    pl = plain.splitlines()
    summ = [ln.strip() for ln in pl if "Overall Summary" in ln]
    print("exit", rr.returncode, "|", summ[-1] if summ else "no Overall Summary (crash/timeout)")
    shown = 0
    for k, ln in enumerate(pl):
        if (" FAILED" in ln and ">" in ln) or "SCRIPT ERROR" in ln or "Parse Error" in ln:
            print("  ", ln.strip())
            for x in pl[k + 1:k + 5]:
                if x.strip() and "Statistics" not in x:
                    print("     ", x.strip()[:300])
            shown += 1
            if shown >= 25:
                break
    print("log:", log)
    return 0 if rr.returncode in (0, 101) else 1


if __name__ == "__main__":
    sys.exit(main())
