#!/usr/bin/env python3
"""Night 02 A2 proof: runs tools/hero_art/a2_proof.tscn windowed with Movie Maker (through the Godot slot, with a hard timeout) and
cuts the stills out of the frames, each shown x3 (nearest) on one sheet: proofs/n2/a2/hud_sheet.png, plus the single stills.
  set CALAMITY_GODOT_SLOT to the lane's slot name, then: python tools/hero_art/a2_proof.py
"""
from __future__ import annotations

import shutil
import sys
import tempfile
from pathlib import Path

from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from godot_slot import run_godot  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "proofs" / "n2" / "a2"
# (frame, file name, caption)
STILLS = [
    (70, "key_card", "first room: bars and the key card"),
    (250, "special", "right click: dash slash, mana 75"),
    (336, "refused", "hold, pool dry: the bar flashes"),
    (470, "skill_tree", "Tab: the skill tree (grapple + sword special on)"),
    (640, "f2_keys", "F2 KEYS tab"),
    (740, "f2_mana", "F2 MANA tab"),
]


def main() -> int:
    OUT.mkdir(parents=True, exist_ok=True)
    tmp = Path(tempfile.mkdtemp(prefix="a2proof_"))
    frames = tmp / "f.png"
    g = run_godot(["--path", str(ROOT), "--write-movie", str(frames), "--fixed-fps", "60", "--resolution", "640x360", "--windowed",
                   "--audio-driver", "Dummy", "res://tools/hero_art/a2_proof.tscn"], exe=r"C:\Godot\Godot.exe", timeout_s=240.0)
    if g.returncode != 0:
        print(g.stdout[-2500:])
        raise SystemExit(f"Godot failed ({g.returncode})")
    pngs = {int(p.stem[1:]): p for p in tmp.glob("f*.png")}
    print(len(pngs), "frames")
    sheet_w, sheet_h = 640 * 2, 360 * 3
    sheet = Image.new("RGB", (sheet_w, sheet_h + 0), (11, 9, 18))
    d = ImageDraw.Draw(sheet)
    first = min(pngs)
    for i, (frame, name, cap) in enumerate(STILLS):
        key = first + frame
        key = min(pngs, key=lambda k: abs(k - key))
        im = Image.open(pngs[key]).convert("RGB")
        im.save(OUT / f"{name}.png")
        x, y = (i % 2) * 640, (i // 2) * 360
        sheet.paste(im, (x, y))
        d.text((x + 4, y + 346), cap, fill=(248, 242, 224))
    sheet.save(OUT / "hud_sheet.png")
    shutil.rmtree(tmp, ignore_errors=True)
    print("wrote", OUT)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
