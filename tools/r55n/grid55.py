"""Run 55 lane N: a batch grid (LANE_RULES GENERATIONS): every candidate at 1x on one sheet beside our kept art of the same subject, numbered,
on the game's dark floor colour; plus a nearest-neighbour 4x copy.
python tools/r55n/grid55.py <out_stem> <kept.png>[,<kept2.png>] <cand_dir_or_glob> [--cols=8] [--bg=#24283a]
writes <out_stem>_1x.png and <out_stem>_4x.png."""
from __future__ import annotations

import glob
import sys
from pathlib import Path

from PIL import Image, ImageDraw


def main() -> None:
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    opts = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
    out, kept, cands = args[0], args[1].split(","), args[2]
    files = sorted(glob.glob(cands + "/*.png") if Path(cands).is_dir() else glob.glob(cands), key=lambda p: (len(p), p))
    cols = int(opts.get("cols", 8))
    bgc = opts.get("bg", "#24283a")
    bg = tuple(int(bgc[i:i + 2], 16) for i in (1, 3, 5)) + (255,)
    ims = [Image.open(k).convert("RGBA") for k in kept] + [Image.open(f).convert("RGBA") for f in files]
    cw = max(i.width for i in ims) + 4
    ch = max(i.height for i in ims) + 10
    n = len(ims)
    rows = (n + cols - 1) // cols
    sheet = Image.new("RGBA", (cols * cw, rows * ch), bg)
    d = ImageDraw.Draw(sheet)
    for i, im in enumerate(ims):
        x, y = (i % cols) * cw, (i // cols) * ch
        sheet.alpha_composite(im, (x + 2, y + 8))
        lab = "KEPT" if i < len(kept) else str(i - len(kept))
        d.text((x + 2, y - 1), lab, fill=(255, 220, 80, 255) if i < len(kept) else (200, 200, 210, 255))
    sheet.save(out + "_1x.png")
    sheet.resize((sheet.width * 4, sheet.height * 4), Image.NEAREST).save(out + "_4x.png")
    print(out + "_1x.png", n - len(kept), "candidates")


if __name__ == "__main__":
    main()
