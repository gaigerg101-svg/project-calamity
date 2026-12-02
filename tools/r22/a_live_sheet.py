"""Compose tools/r22/a_live_capture's PNGs (640x360, the hero near the middle) into contact sheets: crops round the hero at 2x. python tools/r22/a_live_sheet.py <dir> <out_prefix>"""
import sys
from pathlib import Path
from PIL import Image, ImageDraw

d = Path(sys.argv[1]); outp = sys.argv[2]
CROP = (200, 130, 440, 330)  # x0, y0, x1, y1 round the hero (640x360 frame)
S = 2


def sheet(names, out, cols):
    tiles = []
    for n in names:
        p = d / f"{n}.png"
        if p.exists():
            tiles.append((n, Image.open(p).convert("RGB").crop(CROP).resize(((CROP[2] - CROP[0]) * S, (CROP[3] - CROP[1]) * S), Image.NEAREST)))
    if not tiles:
        return
    w, h = tiles[0][1].size
    rows = (len(tiles) + cols - 1) // cols
    img = Image.new("RGB", (cols * (w + 2), rows * (h + 14)), (12, 12, 16))
    dr = ImageDraw.Draw(img)
    for i, (n, t) in enumerate(tiles):
        x, y = (i % cols) * (w + 2), (i // cols) * (h + 14)
        img.paste(t, (x, y + 12))
        dr.text((x + 2, y), n, fill=(230, 230, 230))
    img.save(out)
    print("wrote", out, img.size)


if len(sys.argv) > 3 and sys.argv[3] == "hits":
    CROP = (230, 150, 430, 320)
    sheet([f"ferrum_h{h}_{k}" for h in (1, 2, 3) for k in range(5)], f"{outp}_ferrum.png", 5)
    sheet([f"arcanum_{k}" for k in range(5)] + [f"sagitta_{k}" for k in range(5)] + [f"reaper_{k}" for k in range(6)], f"{outp}_others.png", 5)
    raise SystemExit
sheet([f"heel_{i:02d}" for i in range(6)], f"{outp}_heel.png", 3)
sheet([f"wing_{i:02d}" for i in range(8)], f"{outp}_wings.png", 4)
sheet([f"tier_{w}_{t}_{k:02d}" for w, t in (("ferrum", 3), ("arcanum", 3), ("sagitta", 3), ("ferrum", 4)) for k in (0, 2, 4)], f"{outp}_tier.png", 3)
