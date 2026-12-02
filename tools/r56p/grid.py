#!/usr/bin/env python3
"""Run 56 lane P: a batch's candidates on ONE 1x grid beside our kept art (LANE_RULES "GENERATIONS"), + a 3x nearest copy.
  python tools/r56p/grid.py <out_1x.png> --ref <kept.png>[:x0,y0,x1,y1] --bg <bg.png>:x0,y0 --cols N <candidate.png> ...
Each candidate is drawn over a crop of --bg at its own size (the place's dusk behind it), labelled by index; the reference crop below."""
import sys

from PIL import Image, ImageDraw


def crop_spec(s: str):
    if ":" in s and s.rsplit(":", 1)[1].count(",") >= 1:
        p, c = s.rsplit(":", 1)
        return p, [int(v) for v in c.split(",")]
    return s, None


def main() -> int:
    a = sys.argv[1:]
    out = a[0]
    ref = bg = None
    cols = 4
    files = []
    i = 1
    while i < len(a):
        if a[i] == "--ref":
            ref = crop_spec(a[i + 1]); i += 2
        elif a[i] == "--bg":
            bg = crop_spec(a[i + 1]); i += 2
        elif a[i] == "--cols":
            cols = int(a[i + 1]); i += 2
        else:
            files.append(a[i]); i += 1
    ims = [Image.open(f).convert("RGBA") for f in files]
    cw = max(im.width for im in ims) + 4
    ch = max(im.height for im in ims) + 12
    rows = (len(ims) + cols - 1) // cols
    refim = None
    if ref:
        refim = Image.open(ref[0]).convert("RGBA")
        if ref[1]:
            refim = refim.crop(tuple(ref[1]))
    W = max(cols * cw, refim.width if refim else 0)
    H = rows * ch + ((refim.height + 12) if refim else 0)
    g = Image.new("RGBA", (W, H), (255, 255, 255, 255))
    d = ImageDraw.Draw(g)
    bgim = Image.open(bg[0]).convert("RGBA") if bg else None
    for k, im in enumerate(ims):
        x, y = (k % cols) * cw, (k // cols) * ch
        d.text((x + 1, y), str(k), fill=(0, 0, 0, 255))
        tile = Image.new("RGBA", im.size, (120, 100, 130, 255))
        if bgim is not None:
            bx, by = (bg[1] or [0, 0])[:2]
            tile = bgim.crop((bx, by, bx + im.width, by + im.height))
        tile.alpha_composite(im)
        g.paste(tile, (x, y + 10))
    if refim is not None:
        d.text((1, rows * ch), "kept: " + ref[0].replace("\\", "/").split("/")[-1], fill=(0, 0, 0, 255))
        g.paste(refim, (0, rows * ch + 12))
    g.save(out)
    g.resize((g.width * 3, g.height * 3), Image.NEAREST).save(out.replace("_1x.png", "_3x.png"))
    print(out)
    return 0


if __name__ == "__main__":
    sys.exit(main())
