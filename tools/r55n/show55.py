"""Run 55 lane N: a close look at baked clips: the named clips' drawings in a row at Nx on the dark floor colour, cropped to their union box,
the hold under each (python tools/r55n/show55.py <module> <clip,clip,...> <out.png> [--scale=4]); <module> = fencer55 | ... (bake_all())."""
from __future__ import annotations

import importlib
import sys
from pathlib import Path

from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))


def main() -> None:
    mod = importlib.import_module(sys.argv[1])
    names = sys.argv[2].split(",")
    out = sys.argv[3]
    sc = int(next((a.split("=")[1] for a in sys.argv if a.startswith("--scale=")), 4))
    clips = mod.bake_all()
    holds = {n: h for n, _f, h in mod.BASE_CLIPS + mod.ATTACK_CLIPS}
    frs = [(n, i, im) for n in names for i, im in enumerate(clips[n])]
    x0 = y0 = 10 ** 6
    x1 = y1 = 0
    for _n, _i, im in frs:
        b = im.getchannel("A").getbbox()
        if b:
            x0, y0, x1, y1 = min(x0, b[0]), min(y0, b[1]), max(x1, b[2]), max(y1, b[3])
    x0, y0, x1, y1 = x0 - 2, y0 - 2, x1 + 2, y1 + 2
    w, h = x1 - x0, y1 - y0
    cols = min(len(frs), 8)
    rows = (len(frs) + cols - 1) // cols
    sheet = Image.new("RGBA", (cols * w, rows * (h + 8)), (36, 40, 58, 255))
    d = ImageDraw.Draw(sheet)
    for k, (n, i, im) in enumerate(frs):
        cx, cy = (k % cols) * w, (k // cols) * (h + 8)
        sheet.alpha_composite(im.crop((x0, y0, x1, y1)), (cx, cy))
        d.line([(cx, cy + h - 3), (cx + w, cy + h - 3)], fill=(70, 74, 96, 255))
    big = sheet.resize((sheet.width * sc, sheet.height * sc), Image.NEAREST)
    d = ImageDraw.Draw(big)
    for k, (n, i, im) in enumerate(frs):
        cx, cy = (k % cols) * w * sc, (k // cols) * (h + 8) * sc
        d.text((cx + 3, cy + h * sc + 2), f"{n[:10]} {i} x{holds[n][i]}", fill=(230, 220, 120, 255))
    big.save(out)
    print(out, big.size)


if __name__ == "__main__":
    main()
