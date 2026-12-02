#!/usr/bin/env python3
"""Run 03 A4: the tier contact sheet (proofs/r3/a4/tiers.png). Composites the weapon masks over the hero's own drawings with the tier palettes
of data/weapon_tiers.json, exactly what hero_weapon_tier.gdshader does. Row per weapon: tier 1, tier 4, tier 8 (big set) large, then all 8 tiers
in a row. Nearest-neighbour x3 only for viewing; the game never scales."""
import json
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent.parent
RIG = ROOT / "assets" / "approved" / "hero_rig"
meta = json.loads((RIG / "upper.json").read_text())
CW, CH = meta["cell"]; COLS = meta["atlas_cols"]; PER = meta["per_page"]
tiers = json.loads((ROOT / "data" / "weapon_tiers.json").read_text())
pages = {}


def page(name, pg):
    k = (name, pg)
    if k not in pages:
        f = RIG / (f"{name}.png" if pg == 0 else f"{name}_{pg}.png")
        pages[k] = Image.open(f).convert("RGBA")
    return pages[k]


def cell(name, idx):
    pg, m = divmod(idx, PER)
    x, y = (m % COLS) * CW, (m // COLS) * CH
    return page(name, pg).crop((x, y, x + CW, y + CH))


def hexrgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def render(anim, fr, weapon, tier, big):
    idx = meta["animations"][anim]["first"] + fr
    img = Image.new("RGBA", (CW, CH), (36, 32, 52, 255))
    img.alpha_composite(cell("upper", idx))
    if tier == 1 and not big:
        return img
    pal = [hexrgb(c) for c in tiers["weapons"][weapon]["tiers"][tier - 1]["palette"]]
    mk = cell("upper_wpn4" if big else "upper_wpn", idx)
    px = mk.load(); out = img.load()
    for y in range(CH):
        for x in range(CW):
            r, g, b, a = px[x, y]
            if a > 127:
                k = min(11, (r + 4) // 16)
                out[x, y] = pal[k] + (255,)
    return img


SHOW = [("ferrum", "slash_1@07", 4), ("sagitta", "bow_draw@07", 2), ("umbra", "dag_stab_r@07", 1)]
K = 3
W = CW * K * 11 + 20
rows = len(SHOW) * (CH * K + 14) + 40
sheet = Image.new("RGBA", (W, rows), (20, 18, 30, 255))
d = ImageDraw.Draw(sheet)
y0 = 6
for weapon, anim, fr in SHOW:
    d.text((6, y0), f"{weapon.upper()}  tier 1 | tier 4 | tier 8   then tiers 1-8 (4 and 8 = the big sprite)", fill=(230, 230, 230, 255))
    y = y0 + 12
    x = 4
    for t in (1, 4, 8):
        im = render(anim, fr, weapon, t, t >= 4).resize((CW * K, CH * K), Image.NEAREST)
        sheet.alpha_composite(im, (x, y)); x += CW * K
    x += 20
    for t in range(1, 9):
        im = render(anim, fr, weapon, t, t in (4, 8)).resize((CW * K, CH * K), Image.NEAREST)
        # the strip shows the lower-left part only to fit: crop to 2/3 width
        sheet.alpha_composite(im.crop((0, 0, int(CW * K * 0.8), CH * K)), (x, y)); x += int(CW * K * 0.8)
    y0 += CH * K + 14
out = ROOT / "proofs" / "r3" / "a4" / "tiers.png"
sheet.convert("RGB").save(out)
print("wrote", out, sheet.size)
