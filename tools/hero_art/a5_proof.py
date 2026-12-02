#!/usr/bin/env python3
"""Night 02 A5 proof: runs tools/hero_art/a5_proof.tscn windowed with Movie Maker (through the lane's Godot slot, hard timeout) and cuts the stills out
of the frames: one sheet per event (a window of frames, 8 evenly spaced crops around the hero at x3), proofs/n2/a4/ingame_<event>.png.
  set CALAMITY_GODOT_SLOT to the lane's slot name, then: python tools/hero_art/a5_proof.py"""
from __future__ import annotations

import shutil
import sys
import tempfile
from pathlib import Path

from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from godot_slot import run_godot  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "proofs" / "n2" / "a5"
# event: (first frame, last frame, caption)
EVENTS = {
    "glide": (50, 170, "GLIDE: jump held while falling (wings), moving right"),
    "swing_a": (270, 372, "GRAPPLE SWING: hook up and right, the pull, then the swing"),
    "swing_b": (372, 470, "GRAPPLE SWING: pumping both ways, then a jump lets go"),
    "dash_through": (528, 566, "DAGGERS attack while dashing: the dash-through"),
    "dive_stab": (600, 626, "DAGGERS down + attack in the air: the dive stab"),
}
CW, CH, K, COLS = 150, 124, 3, 4
CX, CY = 100, 280  # crop centre in screen px (the hero stands near x 60, feet near y 318)


def main() -> int:
    OUT.mkdir(parents=True, exist_ok=True)
    tmp = Path(tempfile.mkdtemp(prefix="a5proof_"))
    frames = tmp / "f.png"
    g = run_godot(["--path", str(ROOT), "--write-movie", str(frames), "--fixed-fps", "60", "--resolution", "640x360", "--windowed",
                   "--audio-driver", "Dummy", "res://tools/hero_art/a5_proof.tscn"], exe=r"C:\Godot\Godot.exe", timeout_s=300.0)
    if g.returncode != 0:
        print(g.stdout[-2500:])
        raise SystemExit(f"Godot failed ({g.returncode})")
    pos = {int(ln.split()[1]): (float(ln.split()[2]), float(ln.split()[3])) for ln in g.stdout.splitlines() if ln.startswith("HEROPOS ")}
    pngs = {int(p.stem[1:]): p for p in tmp.glob("f*.png")}
    print(len(pngs), "frames")
    first = min(pngs)
    for name, (a, b, cap) in EVENTS.items():
        picks = [round(a + (b - a) * i / 7) for i in range(8)]
        rows = (len(picks) + COLS - 1) // COLS
        sheet = Image.new("RGB", (COLS * CW * K + (COLS + 1) * 6, rows * (CH * K + 22) + 6), (11, 9, 18))
        d = ImageDraw.Draw(sheet)
        for i, fr in enumerate(picks):
            key = min(pngs, key=lambda k: abs(k - (first + fr)))
            im = Image.open(pngs[key]).convert("RGB")
            hx, hy = pos.get(fr, (60.0, 318.0))
            x0, y0 = int(hx) - 75, int(hy) - 100  # the hero's feet are at (hx, hy)
            crop = im.crop((x0, y0, x0 + CW, y0 + CH)).resize((CW * K, CH * K), Image.NEAREST)
            x, y = 6 + (i % COLS) * (CW * K + 6), 6 + (i // COLS) * (CH * K + 22)
            sheet.paste(crop, (x, y))
            d.text((x + 4, y + CH * K + 4), f"{fr}: {cap}" if i == 0 else f"{fr}", fill=(248, 242, 224))
        sheet.save(OUT / f"ingame_{name}.png")
    shutil.rmtree(tmp, ignore_errors=True)
    print("wrote", OUT)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
