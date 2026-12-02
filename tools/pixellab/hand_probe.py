#!/usr/bin/env python3
"""hand_probe: find the fists of a freshly assembled full-body clip (Run 07 A, session 2). Skin-coloured blobs (the face is the biggest one, the fists are small) are numbered on a 4x sheet and printed,
so the sword's hand socket can be read from a still instead of guessed.

    python -I tools/pixellab/hand_probe.py sword_hit2 out.png
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

ROOT = Path(__file__).resolve().parent.parent.parent
SKIN = [(176, 141, 87), (156, 106, 66), (239, 184, 147), (192, 122, 98)]


def main() -> int:
    clip, out = sys.argv[1], Path(sys.argv[2])
    info = json.loads((ROOT / "data" / "anim" / "hero_pl" / f"{clip}.json").read_text(encoding="utf-8"))
    cw, ch = info["cell"]
    strip = np.array(Image.open(ROOT / "assets" / "approved" / "hero_pl" / f"{clip}.png").convert("RGBA"))
    n = strip.shape[1] // cw
    k = 5
    cols = min(n, 5)
    rows = (n + cols - 1) // cols
    sheet = Image.new("RGB", (cols * cw * k, rows * (ch * k + 14)), (58, 66, 88))
    d = ImageDraw.Draw(sheet)
    for i in range(n):
        cell = strip[:, i * cw:(i + 1) * cw]
        m = np.zeros(cell.shape[:2], bool)
        for c in SKIN:
            m |= (cell[..., :3] == np.array(c)).all(axis=2) & (cell[..., 3] > 127)
        lab, nl = ndimage.label(m, structure=np.ones((3, 3), bool))
        im = Image.fromarray(cell, "RGBA").resize((cw * k, ch * k), Image.NEAREST)
        bg = Image.new("RGBA", im.size, (58, 66, 88, 255))
        bg.alpha_composite(im)
        cx, cy = (i % cols) * cw * k, (i // cols) * (ch * k + 14)
        sheet.paste(bg.convert("RGB"), (cx, cy + 14))
        d.text((cx + 3, cy + 1), f"d{i} {info['holds'][i]}t", fill=(255, 235, 120))
        found = []
        for b in range(1, nl + 1):
            ys, xs = np.where(lab == b)
            if len(xs) < 2:
                continue
            mx, my = float(xs.mean()), float(ys.mean())
            found.append((b, len(xs), round(mx), round(my)))
            d.text((cx + int(mx * k) - 4, cy + 14 + int(my * k) - 5), str(b), fill=(120, 255, 160))
        print(f"d{i}: " + "  ".join(f"[{b}] n={s} ({x},{y})" for b, s, x, y in found))
    out.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out)
    print("sheet", out, sheet.size)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
