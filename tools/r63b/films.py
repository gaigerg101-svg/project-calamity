#!/usr/bin/env python3
"""Run 63 lane B: the B2 / B6 stills the lead looks at (one windowed Godot at a time, silent, B's own slot; Run 46's stage by path with --shots):
   python tools/r63b/films.py shards|pit|kill [--row=on|off]
Writes proofs/r63/b/<what>_<row>/s1_fNNNNN_<state>.png (sRGB, 640x360) and a 1x sheet proofs/r63/b/<what>_<row>_sheet.png of up to 12 stills."""
from __future__ import annotations

import os
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
os.environ.setdefault("CALAMITY_RUN_DIR", "r63")
os.environ.setdefault("CALAMITY_USER_TAG", "calamity-demo-3-r63b")
os.environ.setdefault("CALAMITY_GODOT_SLOT", r"Local\CalamityGodotR63B")
from godot_slot import run_godot  # noqa: E402

SHOTS = {
    "shards": ["--force=ice_shards", "--boss_pct=60", "--max_s=7", "--every=6"],
    "pit": ["--boss_pct=30", "--max_s=9", "--every=30"],
    "kill": ["--force_state=death", "--boss_pct=30", "--max_s=6", "--every=4"],
}


def main() -> int:
    if len(sys.argv) < 2 or sys.argv[1] not in SHOTS:
        print(__doc__)
        return 2
    what = sys.argv[1]
    row = "on"
    for a in sys.argv[2:]:
        if a.startswith("--row="):
            row = a.split("=", 1)[1]
    rel = "proofs/r63/b/%s_%s" % (what, row)
    args = ["--path", str(ROOT), "--resolution", "640x360", "--windowed", "--audio-driver", "Dummy", "--fixed-fps", "60",
            "res://tools/r46f/r46f_fight.tscn", "--", "--bot=none", "--arena=49", "--fights=1", "--seed=1", "--xp=80", "--hero_hp=7",
            "--shots=" + rel, "--f2.r61_feel=on", "--f2.r62_dash_key=on", "--f2.r63_boss_fs=" + row] + SHOTS[what]
    r = run_godot(args, timeout_s=150)
    for line in r.stdout.splitlines():
        if "SCRIPT ERROR" in line or line.startswith("R46F FIGHT") or line.startswith("R46F FORCE"):
            print(line[:300])
    d = ROOT / rel
    pngs = sorted(d.glob("*.png")) if d.exists() else []
    print("stills: %d in %s" % (len(pngs), d))
    try:
        from PIL import Image
    except Exception:
        return 0
    pick = pngs if len(pngs) <= 12 else [pngs[int(i * (len(pngs) - 1) / 11)] for i in range(12)]
    if pick:
        w, h = 640, 360
        sheet = Image.new("RGB", (w * 3, h * ((len(pick) + 2) // 3)), (0, 0, 0))
        for i, p in enumerate(pick):
            sheet.paste(Image.open(p).convert("RGB"), ((i % 3) * w, (i // 3) * h))
        out = ROOT / ("proofs/r63/b/%s_%s_sheet.png" % (what, row))
        sheet.save(out)
        print("sheet: %s" % out)
    return 0


if __name__ == "__main__":
    sys.exit(main())
