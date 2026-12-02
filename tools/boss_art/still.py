#!/usr/bin/env python3
"""Stills from a scene (Night 02 lane B proofs, no video): runs the scene windowed with Movie Maker for N frames inside the
Godot slot (hard kill timeout), keeps the chosen frames as PNGs and an optional contact sheet.

  CALAMITY_GODOT_SLOT='Local\\CalamityGodotLaneB' python tools/boss_art/still.py --scene res://rooms/light/bright_room.tscn \
      --frames 30,60 --out proofs/n2/b1/bright [--tape tests/tapes/x.json] [--sheet] [--scale 2]

Writes <out>_<frame>.png (native 640 x 360 upscaled by --scale with nearest) and, with --sheet, <out>_sheet.png (the frames
side by side). Frame numbers count from 0 at the first rendered frame.
"""
from __future__ import annotations

import argparse
import shutil
import sys
import tempfile
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent.parent
sys.path.insert(0, str(ROOT / "tools"))
from godot_slot import run_godot  # noqa: E402


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--scene", required=True)
    ap.add_argument("--frames", default="30", help="comma list of frame numbers to keep")
    ap.add_argument("--out", required=True)
    ap.add_argument("--tape", default="")
    ap.add_argument("--scale", type=int, default=2)
    ap.add_argument("--sheet", action="store_true")
    ap.add_argument("--cols", type=int, default=0, help="contact sheet columns (default: one row)")
    ap.add_argument("--timeout", type=float, default=150.0)
    ap.add_argument("--extra", default="", help="extra user args after --")
    a = ap.parse_args()
    keep = [int(v) for v in a.frames.split(",") if v.strip()]
    tmp = Path(tempfile.mkdtemp(prefix="still_"))
    frames = tmp / "f.png"
    cmd = ["--path", str(ROOT), "--write-movie", str(frames), "--fixed-fps", "60", "--resolution", "640x360", "--windowed",
           "--audio-driver", "Dummy", "--quit-after", str(max(keep) + 2), a.scene]
    user = []
    if a.tape:
        user += [f"--tape=res://{Path(a.tape).as_posix()}", "--quit-after-tape"]
    if a.extra:
        user += a.extra.split()
    if user:
        cmd += ["--"] + user
    g = run_godot(cmd, exe=r"C:\Godot\Godot.exe", timeout_s=a.timeout)
    if g.returncode != 0 and not sorted(tmp.glob("f*.png")):
        print(g.stdout[-3000:])
        raise SystemExit(f"Godot failed ({g.returncode})" + (" - TIMEOUT, Godot was killed" if g.timed_out else ""))
    pngs = sorted(tmp.glob("f*.png"))
    print(f"{len(pngs)} frames written")
    out = (ROOT / a.out).resolve()
    out.parent.mkdir(parents=True, exist_ok=True)
    kept: list[Image.Image] = []
    for k in keep:
        if k >= len(pngs):
            print(f"frame {k} not rendered (only {len(pngs)})")
            continue
        im = Image.open(pngs[k]).convert("RGB")
        if a.scale > 1:
            im = im.resize((im.width * a.scale, im.height * a.scale), Image.NEAREST)
        im.save(f"{out}_{k}.png")
        kept.append(im)
    if a.sheet and kept:
        cols = a.cols or len(kept)
        rows = (len(kept) + cols - 1) // cols
        w, h = kept[0].size
        sheet = Image.new("RGB", (w * cols, h * rows), (20, 18, 30))
        for i, im in enumerate(kept):
            sheet.paste(im, ((i % cols) * w, (i // cols) * h))
        sheet.save(f"{out}_sheet.png")
    shutil.rmtree(tmp, ignore_errors=True)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
