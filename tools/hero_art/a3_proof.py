#!/usr/bin/env python3
"""Night 02 A3 proof: runs tools/hero_art/a3_proof.tscn windowed with Movie Maker (through the Godot slot, with a hard timeout) and cuts
the parry stills out of the frames: each a 96x80 crop around the hero shown x4 (nearest) on one sheet, proofs/n2/a3/ingame_sheet.png.
  set CALAMITY_GODOT_SLOT to the lane's slot name, then: python tools/hero_art/a3_proof.py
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
OUT = ROOT / "proofs" / "n2" / "a3"
# (frame, caption)
STILLS = [
    (31, "SWORD guard-up"), (34, "perfect: catch + gold flash (frozen)"), (40, "riposte-ready, gold hair rim"), (53, "the counter"),
    (121, "whiff: guard-up"), (127, "hold (cross-guard)"), (140, "lowering"), (147, "-"),
    (211, "MAGIC guard-up + rune ward"), (214, "perfect: catch + gold flash"), (222, "riposte-ready, gold hair rim"), (236, "lowering"),
    (265, "MAGIC ward hold"), (270, "late: steel spark, half blocked"), (276, "guard ends"), (290, "-"),
]
CW, CH, K = 96, 80, 4


def main() -> int:
    OUT.mkdir(parents=True, exist_ok=True)
    tmp = Path(tempfile.mkdtemp(prefix="a3proof_"))
    frames = tmp / "f.png"
    g = run_godot(["--path", str(ROOT), "--write-movie", str(frames), "--fixed-fps", "60", "--resolution", "640x360", "--windowed",
                   "--audio-driver", "Dummy", "res://tools/hero_art/a3_proof.tscn"], exe=r"C:\Godot\Godot.exe", timeout_s=240.0)
    if g.returncode != 0:
        print(g.stdout[-2500:])
        raise SystemExit(f"Godot failed ({g.returncode})")
    pngs = {int(p.stem[1:]): p for p in tmp.glob("f*.png")}
    print(len(pngs), "frames")
    first = min(pngs)
    # the F2 menu with its two-row tab strip (frame 330: the tab key moved the cursor to the PARRY tab or near it)
    Image.open(pngs[min(pngs, key=lambda k: abs(k - (first + 335)))]).convert("RGB").save(OUT / "f2_tabs.png")
    cols = 4
    rows = (len(STILLS) + cols - 1) // cols
    sheet = Image.new("RGB", (cols * CW * K + (cols + 1) * 6, rows * (CH * K + 22) + 6), (11, 9, 18))
    d = ImageDraw.Draw(sheet)
    for i, (frame, cap) in enumerate(STILLS):
        key = min(pngs, key=lambda k: abs(k - (first + frame)))
        im = Image.open(pngs[key]).convert("RGB")
        # the hero stands near the middle of the screen: crop around him
        cx, cy = 70, 280  # in the lab the hero starts at the left edge of the screen, feet on the floor line near y = 318
        crop = im.crop((cx - CW // 2, cy - CH // 2, cx + CW // 2, cy + CH // 2)).resize((CW * K, CH * K), Image.NEAREST)
        x, y = 6 + (i % cols) * (CW * K + 6), 6 + (i // cols) * (CH * K + 22)
        sheet.paste(crop, (x, y))
        d.text((x + 4, y + CH * K + 4), f"{frame}: {cap}", fill=(248, 242, 224))
    sheet.save(OUT / "ingame_sheet.png")
    shutil.rmtree(tmp, ignore_errors=True)
    print("wrote", OUT / "ingame_sheet.png")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
