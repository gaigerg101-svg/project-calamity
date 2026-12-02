#!/usr/bin/env python3
"""Run 53 lane V: the band stills of the Snow rooms, R53 LOOK off and on, then the scores.
  python tools/r53v/band_run.py <abs out dir> [--rooms=trail,falls,ridge,mountain,join] [--tags=off,on] [--extra=row:val,...]
Each room is one Godot launch per tag through tools/godot_slot.py (<= 150 s each); spots are the room's checkpoints (whole frames at 1x).
Then tools/r53v/look_score.py over the dir (scores.json beside the stills)."""
import os
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SPOTS = {
    "trail": "200:320,2218:100,5760:-40,8970:-40,12500:-40",
    "falls": "200:320,950:-440,932:-1200,640:-2340",
    "ridge": "100:320,1320:320,3410:130,6650:130,9640:130",
    "mountain": "200:-760,640:320,2034:-298",
    "join": "100:320,700:320",
}


def main() -> int:
    out = Path(sys.argv[1])
    rooms = SPOTS.keys()
    tags = ["off", "on"]
    extra = ""
    for a in sys.argv[2:]:
        if a.startswith("--rooms="):
            rooms = a.split("=", 1)[1].split(",")
        elif a.startswith("--tags="):
            tags = a.split("=", 1)[1].split(",")
        elif a.startswith("--extra="):
            extra = "," + a.split("=", 1)[1]
    env = dict(os.environ)
    env.setdefault("CALAMITY_RUN_DIR", "r53")
    env.setdefault("CALAMITY_USER_TAG", "calamity-demo-3-r53v")
    env.setdefault("CALAMITY_GODOT_SLOT", "Local\\CalamityGodotR53V")
    bad = 0
    for r in rooms:
        d = out / r
        d.mkdir(parents=True, exist_ok=True)
        for t in tags:
            v = "1" if t == "on" else "0"
            cmd = [sys.executable, "tools/godot_slot.py", "--timeout", "150", "--", "--path", ".", "--resolution", "640x360", "--windowed",
                   "--audio-driver", "Dummy", "res://tools/r53v/band_probe.tscn", "--", f"--out={d.as_posix()}", f"--scene=res://rooms/snow/{r}.tscn",
                   f"--at={SPOTS[r]}", f"--tag={t}", f"--f2=r53_look:{v}{extra}", "--solo=1", "--noenemies"]
            p = subprocess.run(cmd, cwd=ROOT, env=env, capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=200)
            (d / f"{t}.log").write_text(p.stdout + p.stderr, encoding="utf-8")
            errs = [ln for ln in (p.stdout + p.stderr).splitlines() if "SCRIPT ERROR" in ln or "Parse Error" in ln]
            spots = [ln for ln in p.stdout.splitlines() if ln.startswith("BP SPOT")]
            print(f"{r} {t}: spots={len(spots)} errors={len(errs)}")
            for ln in spots:
                print("  " + ln)
            for ln in errs[:5]:
                print("  ! " + ln)
            bad += len(errs)
        subprocess.run([sys.executable, "tools/r53v/look_score.py", str(d), f"--json={(d / 'scores.json').as_posix()}"], cwd=ROOT)
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
