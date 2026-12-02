#!/usr/bin/env python3
"""Run 03 A1 proof: runs tools/hero_art/r3a1_proof.tscn windowed with Movie Maker (through the lane's Godot slot, hard timeout) and cuts the
stills out of the frames: one sheet per event (a window of frames, evenly spaced crops around the hero at x3), proofs/r3/a1/ingame_<event>.png.
  set CALAMITY_GODOT_SLOT to the lane's slot name, then: python tools/hero_art/r3a1_proof.py"""
from __future__ import annotations

import shutil
import sys
import tempfile
from pathlib import Path

from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from godot_slot import run_godot  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "proofs" / "r3" / "a1"
# event: (first frame, last frame, crops, caption, crop box (left of the feet, above the feet, width, height), scale)
EVENTS = {
    "jump": (20, 76, 12, "JUMP leaning forward: stretch, tuck, apex knees high, fall reach", (75, 100, 150, 124), 3),
    "double_jump": (48, 80, 12, "DOUBLE JUMP: gather, snap, ball, unfold, extend", (75, 100, 150, 124), 3),
    "glide": (84, 150, 12, "GLIDE: jump held while falling (wings), moving right", (75, 100, 150, 124), 3),
    "dive": (172, 214, 12, "DIVE: down held while falling", (75, 100, 150, 124), 3),
    "dash_1": (244, 276, 12, "DASH FX 1: wind streak + dust kick-off", (120, 100, 200, 124), 3),
    "dash_2": (304, 336, 12, "DASH FX 2: afterimages + weapon-tinted speed lines", (120, 100, 200, 124), 3),
    "dash_3": (364, 396, 12, "DASH FX 3: impact burst + thin trail", (120, 100, 200, 124), 3),
    "dash_air": (424, 456, 12, "DASH FX 1 in the air", (120, 100, 200, 124), 3),
    "air_swing": (976, 1030, 12, "AIR SWING at the apex: the legs keep following the jump, the upper body swings", (75, 100, 150, 124), 3),
    "awaken": (486, 840, 7, "AWAKENING 0..6 on the F2 slider (head)", (45, 62, 90, 64), 5),
    "flash": (876, 920, 8, "the game's awakening grows: gold flash + halo", (60, 90, 120, 100), 4),
}
COLS = 4
PICK_AT = {"awaken": [486, 540, 600, 660, 720, 780, 840]}


def main() -> int:
    OUT.mkdir(parents=True, exist_ok=True)
    tmp = Path(tempfile.mkdtemp(prefix="r3a1proof_"))
    frames = tmp / "f.png"
    g = run_godot(["--path", str(ROOT), "--write-movie", str(frames), "--fixed-fps", "60", "--resolution", "640x360", "--windowed",
                   "--audio-driver", "Dummy", "res://tools/hero_art/r3a1_proof.tscn"], exe=r"C:\Godot\Godot.exe", timeout_s=420.0)
    if g.returncode != 0:
        print(g.stdout[-2500:])
        raise SystemExit(f"Godot failed ({g.returncode})")
    pos = {int(ln.split()[1]): (float(ln.split()[2]), float(ln.split()[3])) for ln in g.stdout.splitlines() if ln.startswith("HEROPOS ")}
    for ln in g.stdout.splitlines():
        if ln.startswith("STAGE "):
            print(ln)
    pngs = {int(p.stem[1:]): p for p in tmp.glob("f*.png")}
    print(len(pngs), "frames")
    first = min(pngs)
    for name, (a, b, n, cap, box, k) in EVENTS.items():
        left, up, cw, ch = box
        picks = PICK_AT.get(name) or [round(a + (b - a) * i / max(n - 1, 1)) for i in range(n)]
        cols = 7 if name == "awaken" else COLS
        rows = (len(picks) + cols - 1) // cols
        sheet = Image.new("RGB", (cols * cw * k + (cols + 1) * 6, rows * (ch * k + 22) + 6), (11, 9, 18))
        d = ImageDraw.Draw(sheet)
        for i, fr in enumerate(picks):
            key = min(pngs, key=lambda q: abs(q - (first + fr)))
            im = Image.open(pngs[key]).convert("RGB")
            hx, hy = pos.get(fr, (60.0, 318.0))
            x0, y0 = int(hx) - left, int(hy) - up
            crop = im.crop((x0, y0, x0 + cw, y0 + ch)).resize((cw * k, ch * k), Image.NEAREST)
            x, y = 6 + (i % cols) * (cw * k + 6), 6 + (i // cols) * (ch * k + 22)
            sheet.paste(crop, (x, y))
            label = f"{fr}" + (f": {cap}" if i == 0 else "")
            if name == "awaken":
                label = f"STAGE {i}"
            d.text((x + 4, y + ch * k + 4), label, fill=(248, 242, 224))
        sheet.save(OUT / f"ingame_{name}.png")
    shutil.rmtree(tmp, ignore_errors=True)
    print("wrote", OUT)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
