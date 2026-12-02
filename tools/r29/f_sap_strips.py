"""Run 29 lane F: before/after 12 fps strips of the Sapheart's moments with F2 FX > R29 PIXELFX OFF (before) and ON (after), in the game
(tools/r28/b_strip.tscn, god mode: a capture, never a balance run). Writes proofs/r29/fx/sap_<moment>/{before,after}/<moment>_NNN.png and
proofs/r29/fx/sap_<moment>/sheet.png (before row over after row, every 2nd frame, cropped to the arena's play band, 2x).

  python tools/r29/f_sap_strips.py [volley,pod,root_row,slam,tear,kill,spare] [--seconds=2.5]
"""
from __future__ import annotations

import os
import subprocess
import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "proofs" / "r29" / "fx"
CROP = (120, 60, 600, 340)  # the play band: the heart's hollow, the floor, the hero


def capture(moment: str, side: str, seconds: float) -> Path:
    d = OUT / f"sap_{moment}" / side
    d.mkdir(parents=True, exist_ok=True)
    for f in d.glob("*.png"):
        f.unlink()
    args = [sys.executable, str(ROOT / "tools" / "godot_slot.py"), "--timeout", "120", "--", "--path", str(ROOT), "--resolution", "640x360",
            "--windowed", "--audio-driver", "Dummy", "res://tools/r28/b_strip.tscn", "--", f"--out={d.as_posix()}", f"--moment={moment}",
            f"--seconds={seconds}"]
    if side == "before":
        args.append("--f2.r29_pixelfx=false")
    r = subprocess.run(args, cwd=ROOT, capture_output=True, text=True, timeout=200, env=os.environ.copy())
    done = [ln for ln in r.stdout.splitlines() if "STRIP DONE" in ln or "SCRIPT ERROR" in ln]
    print(moment, side, done[-3:] if done else r.stdout[-300:])
    return d


def sheet(moment: str) -> None:
    rows = []
    for side in ("before", "after"):
        fr = sorted((OUT / f"sap_{moment}" / side).glob("*.png"))[::2]
        rows.append([Image.open(f).convert("RGB").crop(CROP) for f in fr])
    n = max(len(r) for r in rows)
    w, h = CROP[2] - CROP[0], CROP[3] - CROP[1]
    cols = min(n, 8)
    lines = (n + cols - 1) // cols
    W = Image.new("RGB", (cols * w, 2 * lines * h + 2 * 14), (12, 10, 18))
    dr = ImageDraw.Draw(W)
    for ri, r in enumerate(rows):
        y0 = ri * (lines * h + 14)
        dr.text((4, y0 + 1), ("BEFORE (R29 PIXELFX OFF)" if ri == 0 else "AFTER (ON)") + f"  {moment}  12 fps, every 2nd frame", fill=(230, 220, 200))
        for i, im in enumerate(r):
            W.paste(im, ((i % cols) * w, y0 + 14 + (i // cols) * h))
    W.save(OUT / f"sap_{moment}" / "sheet.png")


def main() -> int:
    moments = (sys.argv[1] if len(sys.argv) > 1 and not sys.argv[1].startswith("--") else "volley,pod,root_row,slam,tear,kill,spare").split(",")
    seconds = 2.5
    for a in sys.argv[1:]:
        if a.startswith("--seconds="):
            seconds = float(a.split("=", 1)[1])
    for m in moments:
        for side in ("before", "after"):
            capture(m, side, seconds)
        sheet(m)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
