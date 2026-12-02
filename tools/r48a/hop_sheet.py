"""Run 48 lane A: one row per hop take (A pin, model frames f1..f3, B pin) at 2x, to pick in-betweens by eye.
  python tools/r48a/hop_sheet.py <hop> [<hop> ...] [--out=proofs/r48/a/hall/hops_<first>.png]"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
PINS = ROOT / "assets/wip/r48a/pins"
TAKES = ROOT / "assets/wip/r48a/takes"


def main(argv: list[str]) -> int:
    hops = [a for a in argv[1:] if not a.startswith("--")]
    o = dict(a[2:].split("=", 1) for a in argv[1:] if a.startswith("--") and "=" in a)
    s = 2
    cw, ch = 160 * s, 128 * s
    img = Image.new("RGBA", (cw * 5, ch * len(hops)), (40, 36, 52, 255))
    d = ImageDraw.Draw(img)
    for r, h in enumerate(hops):
        files = [PINS / f"{h}_a.png"] + [TAKES / h / f"f{k}.png" for k in (1, 2, 3)] + [PINS / f"{h}_b.png"]
        for k, f in enumerate(files):
            c = Image.open(f).convert("RGBA")
            bg = Image.new("RGBA", c.size, (52, 48, 66, 255))
            bg.alpha_composite(c)
            img.paste(bg.resize((cw, ch), Image.NEAREST), (k * cw, r * ch))
            d.text((k * cw + 3, r * ch + 2), f"{h} {['A', 'f1', 'f2', 'f3', 'B'][k]}", fill=(240, 240, 250, 255))
    out = ROOT / o.get("out", f"proofs/r48/a/hall/hops_{hops[0]}.png")
    img.save(out)
    print(out)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
