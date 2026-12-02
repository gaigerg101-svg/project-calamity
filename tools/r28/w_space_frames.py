"""Run 28 lane W (a copy of tools/r27/w_frames.py writing proofs/r28/frames/): the frames of the story spaces and stills (tools/r27/w_frames.gd) for the judge and the detectors.

  python tools/r28/w_space_frames.py --tag=<tag> [--spaces=home,street,cliff] [--stills=world,ichor] [--timeout=200]

Writes <root>/proofs/r27/frames/w_<tag>/<space>_<stop>.png + frames.json (the Run 26 format: tools/r26/detect.py reads it), sheets/<space>.png
(the stops 2x2 at 2x), runs the detectors (--manifests=<root>) and prints their line. Its own Godot slot (Local\\CalamityGodotR28W).
"""
from __future__ import annotations

import argparse
import json
import os
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "r26"))
from gg_frames import sheet  # noqa: E402


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--tag", required=True)
    ap.add_argument("--spaces", default="home,street,cliff")
    ap.add_argument("--stills", default="")
    ap.add_argument("--timeout", type=int, default=200)
    a = ap.parse_args()
    out = ROOT / "proofs" / "r28" / "frames" / f"w_{a.tag}"
    out.mkdir(parents=True, exist_ok=True)
    os.environ.setdefault("CALAMITY_GODOT_SLOT", "Local\\CalamityGodotR28W")
    os.environ.setdefault("CALAMITY_RUN_DIR", "r28")
    user = ["--out=" + out.as_posix(), "--spaces=" + a.spaces, "--stills=" + a.stills]
    cmd = [sys.executable, str(ROOT / "tools" / "godot_slot.py"), "--timeout", str(a.timeout), "--", "--path", str(ROOT),
           "--resolution", "640x360", "--windowed", "--audio-driver", "Dummy", "res://tools/r28/w_space_frames.tscn", "--"] + user
    res = subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True, errors="replace")
    log = res.stdout + res.stderr
    (out / "godot.log").write_text(log, encoding="utf-8")
    errs = [ln for ln in log.splitlines() if "SCRIPT ERROR" in ln]
    idx = json.loads((out / "frames.json").read_text())["frames"] if (out / "frames.json").exists() else []
    rooms: list[str] = []
    for f in idx:
        if f["room"] not in rooms:
            rooms.append(f["room"])
    (out / "sheets").mkdir(exist_ok=True)
    for r in rooms:
        ps = [out / f["file"] for f in idx if f["room"] == r]
        sheet(ps, 2).save(out / "sheets" / f"{r}.png")
    det = subprocess.run([sys.executable, str(ROOT / "tools" / "r26" / "detect.py"), str(out), "--manifests=" + str(ROOT)], cwd=ROOT,
                         capture_output=True, text=True, errors="replace")
    print(f"W FRAMES {a.tag}: {len(idx)} frames, {len(rooms)} sheets, {len(errs)} SCRIPT ERRORs -> {out}")
    for e in errs[:5]:
        print("  ", e)
    print((det.stdout.strip().splitlines() or ["(no detector output)"])[-1])
    return 0 if idx and not errs else 1


if __name__ == "__main__":
    sys.exit(main())
