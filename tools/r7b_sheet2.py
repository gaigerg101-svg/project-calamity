#!/usr/bin/env python3
"""r7b_sheet2: Run 07 lane B. Contact sheets with real labels (session 1's built-in glyph font printed "AAAA" for letters: this uses Pillow's own font).

    python -I tools/r7b_sheet2.py takes out.png take1 take2 ... [--scale 2]      the 9 frames of each take (frame number under each, hero cell only)
    python -I tools/r7b_sheet2.py clip  out.png clip1 clip2 ... [--scale 3]      every drawing of each clip with the tick it starts on, the sword layer drawn in at its socket

A still image to LOOK at. Nothing here runs in the game.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[1]
TAKES = ROOT / "assets" / "wip" / "hero_pl_b" / "r7" / "takes"
STRIPS = ROOT / "assets" / "approved" / "hero_pl"
CLIPS = ROOT / "data" / "anim" / "hero_pl"
BG = (44, 42, 60, 255)


def font(size: int = 12) -> ImageFont.ImageFont:
    try:
        return ImageFont.load_default(size=size)
    except TypeError:
        return ImageFont.load_default()


def takes(names: list[str], out: str, scale: int = 2) -> None:
    f = font(12)
    cw = 64 * scale + 4
    rows = []
    for n in names:
        fr = sorted((TAKES / n).glob("f*.png"))
        rows.append((n, [Image.open(p).convert("RGBA").crop((8, 8, 72, 72)) for p in fr]))
    cols = max(len(r) for _, r in rows)
    W, H = 6 + 90 + cols * cw, len(rows) * (64 * scale + 20) + 6
    img = Image.new("RGBA", (W, H), BG)
    d = ImageDraw.Draw(img)
    y = 4
    for n, fr in rows:
        d.text((4, y + 4), n, fill=(255, 220, 120), font=f)
        for i, c in enumerate(fr):
            x = 90 + i * cw
            img.alpha_composite(c.resize((64 * scale, 64 * scale), Image.NEAREST), (x, y))
            d.text((x + 2, y + 64 * scale + 2), f"f{i:02d}", fill=(255, 255, 255), font=f)
        y += 64 * scale + 20
    img.convert("RGB").save(out)
    print("sheet", out, img.size)


def sword_overlay(img: Image.Image, cell_xy: tuple[int, int], key: dict, info: dict, sheets: dict, anchor: tuple[int, int], scale: int, cell_size: int) -> None:
    """Draws the sword layer sprite for `key` (hand socket x, y in clip cell px, angle) on the sheet at 3x, the same way HeroPLVisual does for a right-facing hero."""
    step = float(info.get("step", 11.25))
    n = int(info.get("angles", 32))
    k = round(float(key["angle"]) / step) % n
    cols = int(info.get("columns", 16))
    cell = int(info["cell"][0])
    g = info["grip"]
    sheet = sheets["1"]
    crop = sheet.crop(((k % cols) * cell, (k // cols) * cell, (k % cols) * cell + cell, (k // cols) * cell + cell))
    big = crop.resize((cell * scale, cell * scale), Image.NEAREST)
    px = cell_xy[0] + (int(key["x"]) - int(g[0])) * scale
    py = cell_xy[1] + (int(key["y"]) - int(g[1])) * scale
    img.alpha_composite(big, (px, py))


def clips(names: list[str], out: str, scale: int = 3) -> None:
    f = font(13)
    sinfo = json.loads((CLIPS / "sword.json").read_text(encoding="utf-8"))
    sheets = {t: Image.open(STRIPS / v["sheet"]).convert("RGBA") for t, v in sinfo["tiers"].items()} if (STRIPS / "sword").exists() else {}
    rows = []
    for n in names:
        js = json.loads((CLIPS / f"{n}.json").read_text(encoding="utf-8"))
        rows.append((n, js, Image.open(STRIPS / f"{n}.png").convert("RGBA")))
    idle = Image.open(STRIPS / "idle.png").convert("RGBA").crop((0, 0, 64, 64))
    cols = max(len(js["holds"]) for _, js, _ in rows) + 1
    cell = 64
    cw = cell * scale + 6
    W, H = cols * cw + 6, len(rows) * (cell * scale + 40) + 6
    img = Image.new("RGBA", (W, H), BG)
    d = ImageDraw.Draw(img)
    y = 4
    for n, js, st in rows:
        d.text((6, y), f"{n}   {js['ticks']} ticks   {js.get('note', '')}"[:150], fill=(255, 220, 120), font=f)
        y += 18
        cwid, chei = js["cell"]
        img.alpha_composite(idle.resize((cell * scale, cell * scale), Image.NEAREST), (3, y))
        d.text((6, y + cell * scale + 2), "idle", fill=(160, 160, 180), font=f)
        t = 0
        for i, h in enumerate(js["holds"]):
            c = st.crop((i * cwid, 0, (i + 1) * cwid, chei))
            x = 3 + (i + 1) * cw
            big = c.resize((cwid * scale, chei * scale), Image.NEAREST)
            img.alpha_composite(big, (x, y))
            keys = js.get("sword") or []
            if keys and sheets:
                key = keys[min(i, len(keys) - 1)]
                if key.get("front", True):
                    sword_overlay(img, (x, y), key, sinfo, sheets, tuple(js["anchor"]), scale, cwid)
                else:
                    sword_overlay(img, (x, y), key, sinfo, sheets, tuple(js["anchor"]), scale, cwid)
                d.text((x + 2, y + chei * scale + 14), f"{key['angle']:.0f} deg" + ("" if key.get("front", True) else " back"), fill=(200, 200, 255), font=f)
            if js.get("tips"):
                tx, ty = js["tips"][i]
                d.rectangle([x + tx * scale, y + ty * scale, x + tx * scale + scale, y + ty * scale + scale], fill=(255, 40, 40))
            d.text((x + 2, y + chei * scale + 1), f"tick {t + 1}" + (f" (x{h})" if h > 1 else "") + ("  R" if i == js.get("release", -1) else ""), fill=(255, 255, 255), font=f)
            t += h
        y += cell * scale + 22
    img.convert("RGB").save(out)
    print("sheet", out, img.size)


def main() -> int:
    a = sys.argv[1:]
    scale = None
    if "--scale" in a:
        i = a.index("--scale")
        scale = int(a[i + 1])
        del a[i:i + 2]
    mode, out, names = a[0], a[1], a[2:]
    if mode == "takes":
        takes(names, out, scale or 2)
    else:
        clips(names, out, scale or 3)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
