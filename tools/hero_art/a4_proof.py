#!/usr/bin/env python3
"""Night 02 A4 proof: runs tools/hero_art/a4_proof.tscn windowed with Movie Maker (through the lane's Godot slot, hard timeout) and cuts the stills out
of the frames: one sheet per event (a window of frames, 8 evenly spaced crops around the hero at x3), proofs/n2/a4/ingame_<event>.png.
  set CALAMITY_GODOT_SLOT to the lane's slot name, then: python tools/hero_art/a4_proof.py"""
from __future__ import annotations

import shutil
import sys
import tempfile
from pathlib import Path

from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from godot_slot import run_godot  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "proofs" / "n2" / "a4"
# event: (first frame, last frame, caption)
EVENTS = {
    "bow_tap": (18, 40, "BOW tap: raise, draw, loose"),
    "bow_plasma": (68, 112, "BOW right click: hold to charge, release = plasma shot"),
    "magic_tap": (148, 168, "MAGIC tap: the violet laser bolt"),
    "magic_beam": (188, 244, "MAGIC right click: hold to charge, release = beam"),
    "dagger_string": (268, 336, "DAGGERS tap: left stab, right stab, cross cut"),
    "dagger_blink": (373, 408, "DAGGERS right click: blink strike"),
    "sword_dash": (444, 480, "SWORD right click: dash slash"),
    "bow_parry": (528, 560, "BOW parry (perfect)"),
    "dagger_parry": (598, 630, "DAGGER parry (perfect)"),
    "bow_move": (672, 800, "BOW put away while running, then shooting while running, rising, falling"),
    "dagger_move": (810, 960, "DAGGERS at the belt while running, then stabbing running and in the air"),
    "magic_move": (972, 1040, "MAGIC empty hands running, casting while running"),
    "magic_parry": (1078, 1112, "MAGIC parry (perfect): the gold-edged ward"),
}
CW, CH, K, COLS = 150, 96, 3, 4
CX, CY = 100, 280  # crop centre in screen px (the hero stands near x 60, feet near y 318)


def main() -> int:
    OUT.mkdir(parents=True, exist_ok=True)
    tmp = Path(tempfile.mkdtemp(prefix="a4proof_"))
    frames = tmp / "f.png"
    g = run_godot(["--path", str(ROOT), "--write-movie", str(frames), "--fixed-fps", "60", "--resolution", "640x360", "--windowed",
                   "--audio-driver", "Dummy", "res://tools/hero_art/a4_proof.tscn"], exe=r"C:\Godot\Godot.exe", timeout_s=300.0)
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
            x0, y0 = int(hx) - 50, int(hy) - 74  # the hero's feet are at (hx, hy)
            crop = im.crop((x0, y0, x0 + CW, y0 + CH)).resize((CW * K, CH * K), Image.NEAREST)
            x, y = 6 + (i % COLS) * (CW * K + 6), 6 + (i // COLS) * (CH * K + 22)
            sheet.paste(crop, (x, y))
            d.text((x + 4, y + CH * K + 4), f"{fr}: {cap}" if i == 0 else f"{fr}", fill=(248, 242, 224))
        sheet.save(OUT / f"ingame_{name}.png")
    key = min(pngs, key=lambda k: abs(k - (first + 1180)))
    Image.open(pngs[key]).convert("RGB").save(OUT / "f2_specials.png")
    shutil.rmtree(tmp, ignore_errors=True)
    print("wrote", OUT)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
