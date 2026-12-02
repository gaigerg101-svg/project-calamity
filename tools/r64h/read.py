"""Run 64 H: ONE command for a boss reading at REAL damage, level 7 (xp 135), 7 HP: seeds 1, 7, 13, 19 x --per fights (3 = 12 fights, 6 = 24), one
process each through the lane's slot (silent), then the seeds summed (tools/r57/sum24.py or tools/r60b/sum24.py) and the winners' end HP.

    python tools/r64h/read.py procession <tag> [--per=3] [--seeds=1,7,13,19] [--rows=r63_boss_wh,r63_combat,r63_three_weapons,r64_contact] [...stage args]
    python tools/r64h/read.py headmaster <tag> [...]

The shipping rows (r63_boss_wh, r63_combat, r63_three_weapons) are ALWAYS passed; add r64_contact for contact ON (`--contact`).
Logs: proofs/r64/h/balance/<tag>_s<seed>.log. The arrival line (R63H ARRIVAL ...) is printed first for every seed.
"""
from __future__ import annotations

import os
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
os.environ.setdefault("CALAMITY_RUN_DIR", "r64")
os.environ.setdefault("CALAMITY_USER_TAG", "calamity-demo-3-r64h")
os.environ.setdefault("CALAMITY_GODOT_SLOT", r"Local\CalamityGodotR64H")
from godot_slot import run_godot  # noqa: E402

STAGE = {"procession": ("res://tools/r57/boss_balance.tscn", "tools/r57/sum24.py", "r57"),
         "headmaster": ("res://tools/r60b/boss_balance.tscn", "tools/r60b/sum24.py", "r60b")}
SHIP = "r63_boss_wh,r63_combat,r63_three_weapons"


def main() -> int:
    if len(sys.argv) < 3 or sys.argv[1] not in STAGE:
        print(__doc__)
        return 2
    boss, tag = sys.argv[1], sys.argv[2]
    scene, summ, kind = STAGE[boss]
    per, seeds, rows, passthru = 3, [1, 7, 13, 19], SHIP, []
    for a in sys.argv[3:]:
        if a.startswith("--per="):
            per = int(a.split("=", 1)[1])
        elif a.startswith("--seeds="):
            seeds = [int(s) for s in a.split("=", 1)[1].split(",") if s]
        elif a == "--contact":
            rows = SHIP + ",r64_contact"
        elif a.startswith("--rows="):
            rows = SHIP + "," + a.split("=", 1)[1]
        else:
            passthru.append(a)
    out = ROOT / "proofs" / "r64" / "h" / "balance"
    out.mkdir(parents=True, exist_ok=True)
    logs: list[str] = []
    for seed in seeds:
        args = ["--headless", "--path", str(ROOT), "--fixed-fps", "60", "--audio-driver", "Dummy", scene, "--", f"--fights={per}", f"--seed={seed}",
                "--hp=7", "--xp=135", f"--rows={rows}"] + passthru
        r = run_godot(args, timeout_s=1500)
        log = out / f"{tag}_s{seed}.log"
        log.write_text(r.stdout or "", encoding="utf-8")
        logs.append(str(log))
        text = r.stdout or ""
        arrival = next((ln for ln in text.splitlines() if ln.startswith("R63H ARRIVAL")), "R63H ARRIVAL ?")
        errs = text.count("SCRIPT ERROR") + text.count("Parse Error")
        print(f"seed {seed}: script_errors={errs} timed_out={r.timed_out} rows={rows} {arrival}", flush=True)
        if errs:
            for ln in text.splitlines():
                if "SCRIPT ERROR" in ln or "Parse Error" in ln:
                    print("   " + ln[:260])
                    break
    subprocess.run([sys.executable, str(ROOT / summ)] + logs, cwd=str(ROOT))
    subprocess.run([sys.executable, str(ROOT / "tools" / "r63h" / "endhp.py"), tag, "--dir=proofs/r64/h/balance"] + (["--stage=r57"] if kind == "r57" else []), cwd=str(ROOT))
    return 0


if __name__ == "__main__":
    sys.exit(main())
