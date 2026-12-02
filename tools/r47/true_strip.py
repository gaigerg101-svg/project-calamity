"""Run 47 lane A: the played sequence of TRUE-form clips as a labelled strip, the old clip above the new one.
  python tools/r47/true_strip.py --ext=DIR --out=DIR clip [clip ...] [--scale=2] [--cols=8]"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
import true_meter as TM  # noqa: E402

BG = (38, 46, 74)


def strip(sh: TM.Sheets, m: list[int], label: str, s: int, cols: int) -> Image.Image:
    seq, holds = TM.rle(m)
    w, h = TM.CELL
    rows = (len(seq) + cols - 1) // cols
    out = Image.new("RGB", (cols * w * s, rows * (h * s + 12)), BG)
    d = ImageDraw.Draw(out)
    t = 0
    for k, (i, n) in enumerate(zip(seq, holds)):
        x, y = (k % cols) * w * s, (k // cols) * (h * s + 12)
        im = Image.new("RGBA", TM.CELL, BG + (255,))
        im.alpha_composite(Image.fromarray(sh.cell(i)))
        out.paste(im.resize((w * s, h * s), Image.NEAREST).convert("RGB"), (x, y + 12))
        d.text((x + 2, y), f"{label} #{i} t{t}+{n}", fill=(255, 255, 255))
        t += n
    return out


def main(argv: list[str]) -> int:
    o = dict(a[2:].split("=", 1) for a in argv[1:] if a.startswith("--") and "=" in a)
    pos = [a for a in argv[1:] if not a.startswith("--")]
    ext = Path(o["ext"]) if "ext" in o else None
    if ext is not None and not ext.is_absolute():
        ext = TM.ROOT / ext
    out = Path(o.get("out", str(TM.ROOT / "proofs/r47/a/true")))
    out.mkdir(parents=True, exist_ok=True)
    s, cols = int(o.get("scale", 2)), int(o.get("cols", 8))
    new, old = TM.Sheets(ext), TM.Sheets(None)
    for c in pos:
        mo = [int(v) for v in old.maps()[c]["tick_to_frame"]]
        mn = [int(v) for v in new.maps()[c]["tick_to_frame"]]
        a, b = strip(old, mo, "r18", s, cols), strip(new, mn, "r47", s, cols)
        sheet = Image.new("RGB", (max(a.width, b.width), a.height + b.height + 6), (10, 10, 20))
        sheet.paste(a, (0, 0))
        sheet.paste(b, (0, a.height + 6))
        sheet.save(out / f"{c}_old_new.png")
        print(c, sheet.size)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
