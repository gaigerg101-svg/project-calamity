"""Run 63 H: ONE command for a 24-fight reading of either boss (seeds 1, 7, 13, 19 x 6 fights, one process each, through the lane's slot), at REAL
damage, level 7, 7 HP, then the seeds summed (tools/r57/sum24.py or tools/r60b/sum24.py) and the winners' END HP (tools/r63h/endhp.py).

    python tools/r63h/read24.py procession <tag> [--rows=r63_boss_wh,r63_combat,r63_three_weapons] [--rows_off=...] [--weapon=sagitta] [--bot=res://...]
    python tools/r63h/read24.py headmaster <tag> [...]

Logs: proofs/r63/b/balance/<tag>_s<seed>.log (the stage's whole stdout). Silent (headless, no audio).
"""
from __future__ import annotations

import os
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
os.environ.setdefault("CALAMITY_RUN_DIR", "r63")
os.environ.setdefault("CALAMITY_USER_TAG", "calamity-demo-3-r63h")
os.environ.setdefault("CALAMITY_GODOT_SLOT", r"Local\CalamityGodotR63BH")
from godot_slot import run_godot  # noqa: E402

STAGE = {"procession": ("res://tools/r57/boss_balance.tscn", "tools/r57/sum24.py", "r57"),
         "headmaster": ("res://tools/r60b/boss_balance.tscn", "tools/r60b/sum24.py", "r60b")}


def main() -> int:
    if len(sys.argv) < 3 or sys.argv[1] not in STAGE:
        print(__doc__)
        return 2
    boss, tag = sys.argv[1], sys.argv[2]
    scene, summ, kind = STAGE[boss]
    passthru = [a for a in sys.argv[3:]]
    out = ROOT / "proofs" / "r63" / "b" / "balance"
    out.mkdir(parents=True, exist_ok=True)
    logs: list[str] = []
    for seed in (1, 7, 13, 19):
        args = ["--headless", "--path", str(ROOT), "--fixed-fps", "60", "--audio-driver", "Dummy", scene, "--", "--fights=6", f"--seed={seed}",
                "--hp=7", "--xp=135"] + passthru
        r = run_godot(args, timeout_s=1500)
        log = out / f"{tag}_s{seed}.log"
        log.write_text(r.stdout or "", encoding="utf-8")
        logs.append(str(log))
        text = r.stdout or ""
        arrival = next((ln for ln in text.splitlines() if ln.startswith("R63H ARRIVAL")), "R63H ARRIVAL ?")
        errs = text.count("SCRIPT ERROR")
        print(f"seed {seed}: script_errors={errs} timed_out={r.timed_out} {arrival}", flush=True)
    subprocess.run([sys.executable, str(ROOT / summ)] + logs, cwd=str(ROOT))
    subprocess.run([sys.executable, str(ROOT / "tools" / "r63h" / "endhp.py"), tag] + (["--stage=r57"] if kind == "r57" else []), cwd=str(ROOT))
    return 0


if __name__ == "__main__":
    sys.exit(main())
