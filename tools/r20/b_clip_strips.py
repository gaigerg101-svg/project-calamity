#!/usr/bin/env python3
"""Run 20 lane B: before/after strips of Desire's clips straight from the tick maps (every 3rd tick = 20 fps; native drawings at 2x,
feet on the anchor), so a re-timed or bridged clip can be judged without a capture.
  python tools/r20/b_clip_strips.py <before.json> <out_dir> clip [clip ...]"""
from __future__ import annotations

import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]


def main() -> int:
    before = json.loads(Path(sys.argv[1]).read_text(encoding="utf-8"))
    out = Path(sys.argv[2])
    out.mkdir(parents=True, exist_ok=True)
    after = json.loads((ROOT / "assets/bosses/desire_r15/desire.json").read_text(encoding="utf-8"))
    sheet = Image.open(ROOT / "assets/bosses/desire_r15/desire.png").convert("RGBA")
    cw, ch = after["cell"]
    cols = after["atlas_cols"]

    def cell(f: int) -> Image.Image:
        x, y = (f % cols) * cw, (f // cols) * ch
        bg = Image.new("RGBA", (cw, ch), (40, 30, 55, 255))
        bg.alpha_composite(sheet.crop((x, y, x + cw, y + ch)))
        return bg

    for clip in sys.argv[3:]:
        rows = []
        for label, m in (("BEFORE", before), ("AFTER", after)):
            t = m["animations"][clip]["tick_to_frame"]
            rows.append((label, [(i, t[i]) for i in range(0, len(t), 3)]))
        n = max(len(r[1]) for r in rows)
        sc = 1
        W = Image.new("RGB", (n * cw * sc, 2 * (ch * sc + 14)), (16, 10, 20))
        d = ImageDraw.Draw(W)
        for r, (label, cells) in enumerate(rows):
            y0 = r * (ch * sc + 14)
            for j, (tick, f) in enumerate(cells):
                W.paste(cell(f).resize((cw * sc, ch * sc), Image.NEAREST), (j * cw * sc, y0 + 14))
                d.text((j * cw * sc + 2, y0 + 1), f"{label[0]} t{tick} #{f}", fill=(240, 230, 210))
        W.save(out / f"{clip}.png")
        print("wrote", out / f"{clip}.png")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
