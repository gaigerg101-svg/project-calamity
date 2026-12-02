#!/usr/bin/env python3
"""Run 15 lane C: polish the hero's fall clips so he reads as a person falling, not a grey lump.

  python tools/r15/fall_polish.py            writes assets/wip/hero_fall_r15/<clip>.png and proofs/r15/c_fall/ (before / after, numbers)

The method is frozen (CLAUDE.md: no body rewrites), so this never moves a pixel or changes the silhouette (the paper doll's dye masks stay
valid): it only RECOLOURS pixels that are already there, with palette colours:
  * a 1 px rim light on every edge that faces up (the sky and her light are above him): coat / hair -> steel, skin and leather -> skin light;
  * the rest of his outline drops to ink, so against her bright beams he keeps a dark edge;
  * his face and hands get one lighter step so the person reads (the fall is the only place they are this small).
The game loads them in place of the approved strips while F2 HERO > FALL RIM LIGHT is ON (game/actors/hero_pl_visual.gd strip_path).
"""
from __future__ import annotations

import json
import subprocess
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "assets" / "approved" / "hero_pl"
DST = ROOT / "assets" / "hero_fall_r15"
PROOF = ROOT / "proofs" / "r15" / "c_fall"
CLIPS = ["fall_idle", "fall_dive", "fall_dive_hold", "fall_flare", "fall_drift", "fall_reel"]  # fall_tumble: redrawn, tools/r15/tumble_r15.py (same polish)

INK = (11, 9, 18)
CHAR = (35, 32, 43)  # golem_char: his outline / darkest cloth
SLATE = (74, 78, 92)  # golem_slate: his coat
DUSK = (46, 39, 66)
STEEL = (181, 180, 208)
LAVENDER = (118, 108, 152)
LEATHER = {(107, 66, 48), (156, 106, 66)}
SKIN = {(176, 141, 87)}  # desire_gold is his face / hands tone in these strips
SKIN_LIGHT = (239, 184, 147)
BG_SKY = (26, 21, 38)  # the fall's dark sky (palette night)
BG_BEAM = (255, 201, 52)  # her beam's core (ichor_3)


def git_hash() -> str:
    return subprocess.run(["git", "rev-parse", "--short=8", "HEAD"], cwd=ROOT, capture_output=True, text=True).stdout.strip()


def lum(c: tuple) -> float:
    return 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2]


def polish(cell: Image.Image) -> Image.Image:
    im = cell.convert("RGBA")
    px = im.load()
    w, h = im.size
    out = im.copy()
    po = out.load()

    def solid(x: int, y: int) -> bool:
        return 0 <= x < w and 0 <= y < h and px[x, y][3] > 0

    for y in range(h):
        for x in range(w):
            if not solid(x, y):
                continue
            c = px[x, y][:3]
            up_open = not solid(x, y - 1) or (not solid(x - 1, y - 1) and not solid(x + 1, y - 1))
            edge = not (solid(x - 1, y) and solid(x + 1, y) and solid(x, y - 1) and solid(x, y + 1))
            if up_open:  # the rim light: an edge that faces the sky
                po[x, y] = (SKIN_LIGHT if (c in SKIN or c in LEATHER) else STEEL) + (255,)
            elif edge:
                if c in (CHAR, DUSK, SLATE):
                    po[x, y] = INK + (255,)  # a dark edge everywhere else: he holds against her beams
            elif c in SKIN:
                po[x, y] = SKIN_LIGHT + (255,)  # the face and hands: one step lighter, so a person reads
            elif c == SLATE and solid(x, y - 2) and not solid(x, y - 3) and y >= 3:
                po[x, y] = LAVENDER + (255,)  # a second, softer step of the rim on the coat
    return out


def edge_stats(cell: Image.Image, bg: tuple) -> tuple[float, float]:
    px = cell.load()
    w, h = cell.size
    vals = []
    for y in range(h):
        for x in range(w):
            if px[x, y][3] == 0:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                q = (x + dx, y + dy)
                if not (0 <= q[0] < w and 0 <= q[1] < h) or px[q][3] == 0:
                    vals.append(abs(lum(px[x, y][:3]) - lum(bg)))
                    break
    if not vals:
        return 0.0, 0.0
    return round(sum(vals) / len(vals), 1), round(100.0 * sum(1 for v in vals if v < 25) / len(vals), 1)


def main() -> None:
    h = git_hash()
    DST.mkdir(parents=True, exist_ok=True)
    PROOF.mkdir(parents=True, exist_ok=True)
    numbers: dict = {"commit": h, "clips": {}}
    rows = []
    for clip in CLIPS:
        info = json.loads((ROOT / "data" / "anim" / "hero_pl" / f"{clip}.json").read_text())
        cw, ch = info["cell"]
        strip = Image.open(SRC / f"{clip}.png").convert("RGBA")
        n = strip.width // cw
        new = Image.new("RGBA", strip.size, (0, 0, 0, 0))
        before_after = []
        st = {"before_sky": [], "after_sky": [], "before_beam": [], "after_beam": []}
        for i in range(n):
            cell = strip.crop((i * cw, 0, (i + 1) * cw, ch))
            p = polish(cell)
            assert [a[3] for a in p.getdata()] == [a[3] for a in cell.getdata()], "silhouette changed"
            new.paste(p, (i * cw, 0))
            before_after.append((cell, p))
            for tag, im in (("before", cell), ("after", p)):
                st[f"{tag}_sky"].append(edge_stats(im, BG_SKY))
                st[f"{tag}_beam"].append(edge_stats(im, BG_BEAM))
        new.save(DST / f"{clip}.png")
        avg = {k: [round(sum(v[0] for v in vs) / len(vs), 1), round(sum(v[1] for v in vs) / len(vs), 1)] for k, vs in st.items()}
        numbers["clips"][clip] = {"edge_contrast_mean_and_weak_pct": avg}
        rows.append((clip, before_after))
    (PROOF / "numbers.json").write_text(json.dumps(numbers, indent=1))
    # the sheet: per clip, two rows (before, after), each drawing over the dark sky and over a beam stripe, 3x
    cw = ch = 64
    maxn = max(len(r[1]) for r in rows)
    sheet = Image.new("RGB", (maxn * cw * 3 * 2, len(rows) * (ch * 3 * 2 + 14) + 14), (11, 9, 18))
    d = ImageDraw.Draw(sheet)
    y = 0
    for clip, ba in rows:
        for r, idx in (("before", 0), ("after", 1)):
            for i, pair in enumerate(ba):
                for b, bg in enumerate((BG_SKY, BG_BEAM)):
                    tile = Image.new("RGBA", (cw, ch), bg + (255,))
                    if b == 1:  # a beam stripe across the middle, sky above and below: his edge on both
                        tile = Image.new("RGBA", (cw, ch), BG_SKY + (255,))
                        ImageDraw.Draw(tile).rectangle((0, 22, cw, 44), fill=BG_BEAM + (255,))
                    tile.alpha_composite(pair[idx])
                    sheet.paste(tile.resize((cw * 3, ch * 3), Image.NEAREST).convert("RGB"), ((i * 2 + b) * cw * 3, y))
            d.text((4, y + 2), f"{clip} {r}", fill=(255, 201, 52))
            y += ch * 3
        y += 14
    d.text((4, y), f"{h}  hero fall clips, before / after the Run 15 polish (3x): each drawing over the dark sky, then across a beam", fill=(181, 180, 208))
    sheet.save(PROOF / "fall_before_after_3x.png")
    print(json.dumps(numbers, indent=1))


if __name__ == "__main__":
    main()
