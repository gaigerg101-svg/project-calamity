#!/usr/bin/env python3
"""Run 18 lane B: 24 x 24 crops round the eye socket (red box) of the first drawings of some hero clips, 8x. python -I tools/r18b/eye_zoom.py out.png clip ..."""
import json
import sys
from pathlib import Path
from PIL import Image, ImageDraw
ROOT = Path(__file__).resolve().parents[2]
out, clips = sys.argv[1], sys.argv[2:]
S, N = 8, 6
img = Image.new("RGBA", (N * 24 * S, len(clips) * (24 * S + 12)), (26, 21, 38, 255))
d = ImageDraw.Draw(img)
for r, clip in enumerate(clips):
    im = Image.open(ROOT / "assets/approved/hero_pl" / f"{clip}.png").convert("RGBA")
    st = json.loads((ROOT / "data/anim/hero_pl/sockets" / f"{clip}_sockets.json").read_text())["strips"][clip]
    cw = (st.get("cell") or [64, 64])[0]
    for k, dr in enumerate(st["drawings"][:N]):
        if "eye" not in dr:
            continue
        ex, ey = dr["eye"]
        c = im.crop((dr["i"] * cw + ex - 12, ey - 12, dr["i"] * cw + ex + 12, ey + 12)).resize((24 * S, 24 * S), Image.NEAREST)
        x0, y0 = k * 24 * S, r * (24 * S + 12)
        img.alpha_composite(c, (x0, y0))
        d.rectangle([x0 + 12 * S, y0 + 12 * S, x0 + 13 * S - 1, y0 + 13 * S - 1], outline=(255, 0, 0, 255), width=2)
    d.text((2, r * (24 * S + 12) + 24 * S), clip, fill=(255, 200, 50, 255))
img.save(out)
print(out)
