"""Run 42 L: one gdUnit4 suite through godot_slot: python tools/r42l/run_suite.py <suite name without .gd> (CALAMITY_RUN_DIR=r42, the lane's slot)."""
import os
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
os.environ.setdefault("CALAMITY_RUN_DIR", "r42")
os.environ.setdefault("CALAMITY_GODOT_SLOT", r"Local\CalamityGodotR42L")
from godot_slot import run_godot  # noqa: E402

for s in sys.argv[1:]:
    rr = run_godot(["--headless", "--path", str(ROOT), "-s", "-d", "--remote-debug", "tcp://127.0.0.1:1",
                    "res://addons/gdUnit4/bin/GdUnitCmdTool.gd", "-a", f"res://tests/{s}.gd", "--ignoreHeadlessMode", "-c"], timeout_s=400)
    plain = re.sub(r"\x1b\[[0-9;]*m", "", rr.stdout)
    stat = [ln.strip() for ln in plain.splitlines() if ln.strip().startswith("Statistics:")]
    Path(ROOT / "proofs" / "r42" / "l" / f"suite_{s}.txt").write_text(plain, encoding="utf-8")
    print(s, "->", stat[-1] if stat else "no statistics (crash/timeout)")
    for ln in plain.splitlines():
        if "FAILED" in ln or "Expecting" in ln or "SCRIPT ERROR" in ln or "Parse Error" in ln or "failure_message" in ln or "but was" in ln or "line " in ln.lower() and "test" in ln:
            print("   ", ln.strip()[:240])
