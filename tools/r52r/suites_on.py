"""Run 52 R: the flip check for F2 SNOW BOSS > R52 RIMEFANG (from tools/r51r/suites_on.py, Run 51 Q's method): every Rimefang suite in ONE Godot with the row ON by default (the
worktree's game/ui/menus/f2_tunables.gd R52_RIMEFANG_DEFAULT set true for the run, restored after, never committed), so a suite that breaks when the lead flips the row shows now.
  python tools/r52r/suites_on.py [--timeout=590] [suite ...]     (no suites: every tests/*.gd that names the boss: Run 51's grep + r52_r_*)"""
from __future__ import annotations

import os
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
F2 = ROOT / "game/ui/menus/f2_tunables.gd"
PAT = re.compile(r"RimefangR46|rimefang_r46|rimefang_r49|rimefang_r50|rimefang_r51|rimefang_r52|arena49|boss49|r49_den|r49_rig_anim|r50_|r51_|r52_r_|R49Selector|R49Utility|RimefangClips|R46Look")


def main() -> int:
    args = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
    names = [a for a in sys.argv[1:] if not a.startswith("--")]
    if not names:
        names = sorted(p.stem for p in (ROOT / "tests").glob("*.gd") if PAT.search(p.read_text(encoding="utf-8", errors="replace")))
    os.environ.setdefault("CALAMITY_RUN_DIR", "r52")
    os.environ.setdefault("CALAMITY_USER_TAG", "calamity-demo-3-r52r")
    os.environ.setdefault("CALAMITY_GODOT_SLOT", "Local\\CalamityGodotR52R")
    os.environ["CALAMITY_FIXED_FPS"] = "1"
    from godot_slot import run_godot  # noqa: E402
    src = F2.read_bytes()
    txt = src.decode("utf-8")
    flipped = re.sub(r"(const R52_RIMEFANG_DEFAULT: bool = )false", r"\1true", txt, count=1)
    assert flipped != txt, "R52_RIMEFANG_DEFAULT not found"
    try:
        F2.write_bytes(flipped.encode("utf-8"))
        cmd = ["--headless", "--path", str(ROOT), "--fixed-fps", "60", "-s", "-d", "--remote-debug", "tcp://127.0.0.1:1", "res://addons/gdUnit4/bin/GdUnitCmdTool.gd"]
        for n in names:
            cmd += ["-a", f"res://tests/{n}.gd"]
        cmd += ["--ignoreHeadlessMode", "-c"]
        rr = run_godot(cmd, timeout_s=int(args.get("timeout", "590")))
    finally:
        F2.write_bytes(src)
    plain = re.sub(r"\x1b\[[0-9;]*m", "", rr.stdout)
    out = Path(os.environ.get("TEMP", ".")) / "r52r_suites_on.txt"
    out.write_text(plain, encoding="utf-8")
    fails = [ln.strip() for ln in plain.splitlines() if " FAILED" in ln and "res://tests/" in ln]
    errs = [ln.strip() for ln in plain.splitlines() if "SCRIPT ERROR" in ln or "Parse Error" in ln]
    stat = [ln.strip() for ln in plain.splitlines() if "Overall Summary" in ln or ln.strip().startswith("Statistics:")]
    print(f"{len(names)} suites, R52 RIMEFANG ON by default; log {out}")
    print(stat[-1] if stat else "no statistics (crash/timeout)")
    for f in fails[:30]:
        print("  FAIL " + f)
    for e in errs[:10]:
        print("  ERR " + e[:200])
    return 0 if not fails and stat else 1


if __name__ == "__main__":
    raise SystemExit(main())
