"""Run 09 B5: the armour sets side by side, as the game dyes them (the same rule as PaperDoll.dye_image: a region's source colours, sorted
dark -> light, map onto the dye's ramp, "ramp@a-b" = colours a..b of it; glow "rim" = the topmost pixel of each column of the region in the
ramp's brightest colour, "sole" = the lowest). Reads the looks from data/gear.json, so the sheet always shows the data.

Writes proofs/r9/b5/armour_sets.png: one row per set (Academy = the bare drawing, then every armor row of gear.json), four drawings each
(idle, run, jump fall, hit 1), in colour and in greyscale, 3x; prints each set's mean body luminance, the smallest difference between two
sets and the count of off-palette pixels.   python tools/paperdoll/armour_sheet.py
"""
from __future__ import annotations

import json
import os

from PIL import Image, ImageDraw

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
CLIPS = os.path.join(ROOT, "data", "anim", "hero_pl")
STRIPS = os.path.join(ROOT, "assets", "approved", "hero_pl")
OUT = os.path.join(ROOT, "proofs", "r9", "b5", "armour_sets.png")
DRAWINGS = [("idle", 0), ("run", 2), ("jump_fall", 1), ("sword_hit1", 3)]
BG = (96, 112, 96, 255)


def rgb(h: str) -> tuple:
    return (int(h[1:3], 16), int(h[3:5], 16), int(h[5:7], 16), 255)


def lum(c) -> float:
    return 0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2]


def ramp(pal: dict, name: str) -> tuple[list, tuple]:
    base, _, rng = name.partition("@")
    full = pal["ramps"][base]
    top = rgb(full[-1])
    if rng:
        a, _, b = rng.partition("-")
        full = full[int(a): int(b or a) + 1]
    return [rgb(h) for h in full], top


def dye(cell: Image.Image, mask: Image.Image, look: dict, pal: dict, regions: dict) -> Image.Image:
    out = cell.copy()
    op, mp, cp = out.load(), mask.load(), cell.load()
    w, h = cell.size
    glow = look.get("glow", {})
    for region, rname in look.get("dye", {}).items():
        want = rgb(regions[region])
        cols, top = ramp(pal, rname)
        pts = [(x, y) for y in range(h) for x in range(w) if mp[x, y] == want]
        src = sorted({cp[x, y][:3] for x, y in pts}, key=lum)
        k = len(src)
        lut = {c: cols[int(round(i * (len(cols) - 1) / max(1, k - 1)))] for i, c in enumerate(src)}
        for x, y in pts:
            c = lut[cp[x, y][:3]]
            g = glow.get(region, "")
            if g == "rim" and (y == 0 or mp[x, y - 1] != want):
                c = top
            elif g == "sole" and (y == h - 1 or mp[x, y + 1] != want):
                c = top
            op[x, y] = c
    return out


def main() -> int:
    pal = json.load(open(os.path.join(ROOT, "art", "palette.json"), encoding="utf-8-sig"))
    legal = {rgb(m["hex"])[:3] for m in pal["master"] + pal["extended"]}
    regions = json.load(open(os.path.join(CLIPS, "sockets", "regions.json"), encoding="utf-8"))["regions"]
    gear = json.load(open(os.path.join(ROOT, "data", "gear.json"), encoding="utf-8-sig"))
    sets = [("Academy (bare)", {})] + [(it["name"], it.get("look", {})) for it in gear["items"] if it["slot"] == "armor" and it.get("look", {}).get("dye")]
    rows, means, off = [], [], 0
    for name, look in sets:
        tiles, ls = [], []
        for clip, i in DRAWINGS:
            info = json.load(open(os.path.join(CLIPS, clip + ".json"), encoding="utf-8-sig"))
            cw, ch = info["cell"]
            cell = Image.open(os.path.join(STRIPS, clip + ".png")).convert("RGBA").crop((i * cw, 0, (i + 1) * cw, ch))
            mask = Image.open(os.path.join(STRIPS, "masks", clip + ".png")).convert("RGBA").crop((i * cw, 0, (i + 1) * cw, ch))
            d = dye(cell, mask, look, pal, regions) if look else cell
            px = [p for p in d.getdata() if p[3] == 255]
            off += sum(1 for p in px if p[:3] not in legal)
            ls.extend(lum(p) for p in px)
            bb = d.getbbox()
            d = d.crop((max(0, bb[0] - 2), max(0, bb[1] - 2), min(cw, bb[2] + 2), min(ch, bb[3] + 2)))
            tiles.append(d)
        means.append((name, sum(ls) / len(ls)))
        rows.append((name, tiles))
    sc = 3
    th = max(t.size[1] for _, ts in rows for t in ts)
    tw = sum(t.size[0] + 4 for t in rows[0][1])
    W = (tw * 2 + 30) * sc
    H = len(rows) * (th * sc + 18) + 30
    out = Image.new("RGBA", (W, H), (30, 30, 36, 255))
    dr = ImageDraw.Draw(out)
    dr.text((4, 4), "armour sets (colour | greyscale), idle / run / fall / hit 1, 3x; mean body luminance in the label", fill=(230, 230, 230, 255))
    y = 24
    for (name, tiles), (_, m) in zip(rows, means):
        dr.text((4, y), "%s   mean luminance %.0f" % (name, m), fill=(230, 230, 230, 255))
        y += 14
        x = 4
        for gray in (False, True):
            for t in tiles:
                bg = Image.new("RGBA", t.size, BG)
                bg.alpha_composite(t)
                if gray:
                    bg = bg.convert("L").convert("RGBA")
                out.paste(bg.resize((t.size[0] * sc, t.size[1] * sc), Image.NEAREST), (x, y + (th - t.size[1]) * sc))
                x += (t.size[0] + 4) * sc
            x += 30
        y += th * sc + 4
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    out.save(OUT)
    diffs = [abs(a[1] - b[1]) for i, a in enumerate(means) for b in means[i + 1:]]
    for n, m in means:
        print("%-20s mean luminance %.1f" % (n, m))
    print("smallest difference between two sets: %.1f; off-palette pixels: %d; sheet %s" % (min(diffs), off, OUT))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
