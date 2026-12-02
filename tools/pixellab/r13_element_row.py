#!/usr/bin/env python3
"""r13_element_row: the pick row for the five skill-element bodies (Run 13 lane B). Each candidate's middle frame, alpha hard-cut, standing in front of the hero's
idle drawing at game size on a dark floor, every pixel 2x. One row per element, three candidates A B C.

    python -I tools/pixellab/r13_element_row.py        -> proofs/fx_pick/rows/r13b_elements.png and proofs/r13/b/element_pick.png

Candidates: proofs/r13/b/el_cand.json, rendered by tools/pixelfx/tools/render.mjs --sheet in each element's palette (proofs/r13/b/el_pal.json).
"""
from __future__ import annotations

import glob
import json
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
B = ROOT / "proofs" / "r13" / "b"
SHAPE = {"fire": "rising tongues", "frost": "a still crystal ring", "storm": "forked zigzags", "void": "an inward spiral", "blood": "falling crescents"}
CW, CH, K = 240, 150, 2
FLOOR_Y = 130


def mid_frame(d: Path) -> Image.Image:
    js = sorted(glob.glob(str(d / "**" / "*.json"), recursive=True))
    js = [j for j in js if not j.endswith("contact.json")]
    info = json.loads(Path(js[0]).read_text(encoding="utf-8"))
    sheet = Image.open(js[0][:-5] + ".png").convert("RGBA")
    best, best_n = None, -1
    for fr in info["frames"]:  # the fullest frame: a strike's middle frame can be its fading tail
        f = fr["frame"]
        im = sheet.crop((f["x"], f["y"], f["x"] + f["w"], f["y"] + f["h"]))
        n = sum(1 for v in im.getchannel("A").getdata() if v >= 128)
        if n > best_n:
            best, best_n = im, n
    a = best.getchannel("A").point(lambda v: 255 if v >= 128 else 0)
    best.putalpha(a)
    return best


def to_ramp(im: Image.Image, ramp: list[str]) -> Image.Image:
    """Every opaque pixel onto the element's ramp by brightness (some effects ignore the palette option): darkest of the image -> first colour, brightest -> last."""
    cols = [tuple(int(h[i:i + 2], 16) for i in (1, 3, 5)) for h in ramp]
    cols.sort(key=lambda c: 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2])
    px = im.load()
    lum = [0.2126 * r + 0.7152 * g + 0.0722 * b for (r, g, b, a) in im.getdata() if a == 255]
    if not lum:
        return im
    lo, hi = min(lum), max(lum)
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if a == 255:
                t = 0.0 if hi == lo else (0.2126 * r + 0.7152 * g + 0.0722 * b - lo) / (hi - lo)
                px[x, y] = cols[min(len(cols) - 1, int(t * len(cols)))] + (255,)
    return im


def main() -> int:
    cands = json.loads((B / "el_cand.json").read_text(encoding="utf-8"))
    pal = json.loads((B / "el_pal.json").read_text(encoding="utf-8"))
    hero = Image.open(ROOT / "assets/approved/hero_pl/idle.png").convert("RGBA").crop((0, 0, 64, 64))
    rows = list(cands.items())
    sheet = Image.new("RGB", (3 * CW * K + 8, len(rows) * (CH * K + 18)), (20, 20, 28))
    d = ImageDraw.Draw(sheet)
    for r, (el, ids) in enumerate(rows):
        for c, fx in enumerate(ids):
            cell = Image.new("RGBA", (CW, CH), (27, 28, 42, 255))
            ImageDraw.Draw(cell).rectangle((0, FLOOR_Y, CW, CH), fill=(58, 60, 88, 255))
            cell.alpha_composite(hero, (20, FLOOR_Y - 59))  # his feet on the floor (the idle's baseline row is 59)
            e = to_ramp(mid_frame(B / "el_cand" / f"{el}_{'abc'[c]}"), pal[el][1:])  # the palette's first entry is the outline ink
            ex = 150 - e.width // 2
            ey = FLOOR_Y - e.height + 6 if e.height < 110 else (CH - e.height) // 2
            cell.alpha_composite(e, (max(-e.width, ex), max(-e.height, ey)))
            x0, y0 = c * (CW * K + 4), r * (CH * K + 18)
            d.text((x0 + 4, y0 + 2), f"{el} {'ABC'[c]}: {fx} ({e.width}x{e.height})  want: {SHAPE[el]}", fill=(255, 235, 120))
            sheet.paste(cell.convert("RGB").resize((CW * K, CH * K), Image.NEAREST), (x0, y0 + 16))
    (ROOT / "proofs/fx_pick/rows").mkdir(parents=True, exist_ok=True)
    sheet.save(ROOT / "proofs/fx_pick/rows/r13b_elements.png")
    sheet.save(B / "element_pick.png")
    print(sheet.size)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
