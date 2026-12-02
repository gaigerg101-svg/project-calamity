#!/usr/bin/env python3
"""Run 17 lane C: a capture next to its mock-up, one row each, both at 640 x 360 (the mock-up fitted), labelled. The brief: every capture
is judged next to the mock-up it draws from.

    python tools/r17c/side_by_side.py OUT.png capture.png:15 capture2.png:03 ...
"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image, ImageDraw

MOCK = Path("C:/Users/gaige/calamity-demo-3/docs/art_ref/finale_mockups")
NAMES = {p.name.split("_")[0]: p for p in sorted(MOCK.glob("*.png"))}


def main() -> None:
    out = sys.argv[1]
    pairs = [a.rsplit(":", 1) for a in sys.argv[2:]]
    W = Image.new("RGB", (1280, 380 * len(pairs)), (12, 10, 18))
    d = ImageDraw.Draw(W)
    for i, (cap, mk) in enumerate(pairs):
        y = i * 380
        d.text((6, y + 3), f"capture {Path(cap).name}", fill=(230, 230, 240))
        d.text((646, y + 3), f"mock-up {NAMES[mk].name}", fill=(230, 230, 240))
        W.paste(Image.open(cap).convert("RGB").resize((640, 360), Image.NEAREST), (0, y + 20))
        W.paste(Image.open(NAMES[mk]).convert("RGB").resize((640, 360)), (640, y + 20))
    W.save(out)
    print(out)


if __name__ == "__main__":
    main()
