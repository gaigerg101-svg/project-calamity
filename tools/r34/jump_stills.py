#!/usr/bin/env python3
"""Run 34 T: one still sheet per JUMP TO beat (the lead and the builders use it to look at a beat after `--jump=<id>`).
  CALAMITY_RUN_DIR=r34 CALAMITY_GODOT_SLOT='Local\CalamityGodotR34T' python tools/r34/jump_stills.py <out_dir> id[:f1,f2,..] [id ...]
Each beat is one Movie Maker run (tools/boss_art/still.py) of the title with `--jump=<id>`; default frames 60,180,360."""
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent
out = Path(sys.argv[1])
import json  # noqa: E402

NO_CAPTURE = {b["id"] for b in json.loads((ROOT / "data/test/jumps.json").read_text(encoding="utf-8"))["beats"] if b.get("no_capture")}
for spec in sys.argv[2:]:
    bid, _, frames = spec.partition(":")
    if bid in NO_CAPTURE:
        print(bid, "REFUSED: past the Hall's gate (data/test/jumps.json no_capture): stills stop at the gate", flush=True)
        continue
    frames = frames or "60,180,360"
    cmd = [sys.executable, str(ROOT / "tools/boss_art/still.py"), "--scene", "res://rooms/showcase/title.tscn", "--frames", frames,
           "--out", str(out / bid), "--scale", "1", "--sheet", "--timeout", "240", f"--extra=--jump={bid}"]
    r = subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True)
    print(bid, "ok" if r.returncode == 0 else "FAILED " + r.stdout[-300:] + r.stderr[-300:], flush=True)
