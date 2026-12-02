#!/usr/bin/env python3
"""Run 10 C3 (lane C): the 12 px icons of the skill nodes (data/skill_nodes.json), drawn at native size in ONE style with lane D's item
icons (tools/ui/build_item_icons.py): a 1 px ink outline, light from the top left, at most 4 tones of the page's own ramp (sword crimson,
magic violet, bow teal, move steel + Ichor gold), the shape in the middle 10 x 10. Each icon is the move's own silhouette: a spiral for
Spin Slash, a scythe for Reaper, a pillar on a ring, a falling star, an eclipse, a bow loosing a beam, three fanned arrows, a hook ...

  python tools/r10c_skill_icons.py

Writes assets/skill_icons/r10c/<node id>.png and the check sheet proofs/r10/c/skill_icons.png (each icon at 1x and 4x with its name).
"""
from __future__ import annotations

import json
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "skill_icons" / "r10c"
PROOF = ROOT / "proofs" / "r10" / "c" / "skill_icons.png"
PAL = json.loads((ROOT / "art" / "palette.json").read_text(encoding="utf-8"))
ALLOWED = {c["hex"].lower() for c in PAL["master"]}


def hx(h: str) -> tuple[int, int, int, int]:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), 255)


INK = hx("0b0912")
RAMPS = {
    "sword": [hx(c) for c in ["4e1030", "9a1d3c", "e0314a", "ff7a66"]],
    "magic": [hx(c) for c in ["2e2273", "5b47c9", "8f80f0", "d0c8ff"]],
    "bow": [hx(c) for c in ["0c3f4c", "14808a", "2ed0be", "9af5dc"]],
    "move": [hx(c) for c in ["4a4166", "766c98", "b5b4d0", "f8f2e0"]],
}
GOLD = [hx(c) for c in ["8a4410", "e08a14", "ffc934", "fff08a"]]
WHITE = hx("f8f2e0")

# ---------------------------------------------------------------- shapes: each draws on a 12 x 12 mask (1 = body, 2 = accent) with ImageDraw
# (no anti-aliasing at native size), inside 1..10 so the outline fits.


def L(d, pts, v=1, w=1):
    d.line(pts, fill=v, width=w)


def spiral(d):
    L(d, [(6, 2), (8, 2), (9, 3), (10, 5), (10, 7), (9, 9), (7, 10), (5, 10), (3, 9), (2, 7), (2, 5), (3, 4), (5, 3)])
    L(d, [(6, 5), (7, 6), (6, 7), (5, 6)], 2)


def blade_diag(d):
    L(d, [(2, 10), (9, 3)], 1, 2)
    L(d, [(9, 2), (10, 2)], 2)


def chevrons(d, n=2):
    for i in range(n):
        x = 2 + i * 4
        L(d, [(x, 3), (x + 3, 6), (x, 9)], 1 if i < n - 1 else 2)


SHAPES = {
    "sword_dash_slash": lambda d: (blade_diag(d), L(d, [(1, 5), (3, 5)], 2), L(d, [(1, 8), (4, 8)], 2)),
    "sword_spin": spiral,
    "sword_cleave": lambda d: (L(d, [(6, 1), (6, 7)], 1, 2), L(d, [(4, 7), (8, 7)], 1), L(d, [(2, 10), (4, 9), (6, 10), (8, 9), (10, 10)], 2)),
    "sword_reaper": lambda d: (L(d, [(5, 11), (8, 1)], 1), L(d, [(8, 1), (5, 1), (3, 2), (2, 3), (1, 5), (1, 7)], 2), L(d, [(7, 2), (4, 2), (3, 3)], 2)),
    "sword_dash_reset": lambda d: (chevrons(d, 2), L(d, [(2, 1), (6, 1), (9, 2)], 2)),
    "sword_spin_pull": lambda d: (L(d, [(1, 3), (4, 6), (1, 9)], 1), L(d, [(11, 3), (8, 6), (11, 9)], 1), d.ellipse((5, 5, 7, 7), fill=2)),
    "sword_cleave_wave": lambda d: (L(d, [(1, 10), (3, 8), (5, 5), (7, 3), (9, 3), (10, 5)], 1, 2), L(d, [(8, 6), (10, 8), (11, 10)], 2)),
    "sword_reap_heal": lambda d: (d.polygon([(6, 10), (2, 6), (2, 3), (4, 2), (6, 4), (8, 2), (10, 3), (10, 6)], fill=1), L(d, [(3, 3), (4, 3)], 2)),
    "sword_bleed": lambda d: (d.polygon([(6, 1), (9, 6), (9, 8), (8, 10), (4, 10), (3, 8), (3, 6)], fill=1), L(d, [(5, 6), (5, 8)], 2)),
    "magic_beam": lambda d: (d.ellipse((1, 4, 5, 8), fill=2), L(d, [(5, 6), (11, 6)], 1, 3), L(d, [(5, 6), (11, 6)], 2)),
    "magic_pillar": lambda d: (d.rectangle((5, 1, 7, 9), fill=1), L(d, [(2, 10), (10, 10)], 2), L(d, [(6, 2), (6, 8)], 2)),
    "magic_starfall": lambda d: ([d.point(pt, fill=2) for pt in [(9, 1), (8, 2), (5, 4), (4, 5), (10, 6), (9, 7)]], d.polygon([(3, 7), (4, 9), (3, 11), (2, 9)], fill=2), d.polygon([(8, 8), (9, 10), (8, 11), (7, 10)], fill=2), L(d, [(1, 9), (5, 9)], 2), L(d, [(6, 10), (10, 10)], 2)),
    "magic_void": lambda d: (d.ellipse((1, 1, 11, 11), fill=2), d.ellipse((3, 3, 9, 9), fill=3), d.point((8, 3), fill=2)),
    "magic_beam_shock": lambda d: L(d, [(7, 1), (4, 6), (7, 6), (4, 11)], 2, 2),
    "magic_pillar_twice": lambda d: (d.rectangle((2, 2, 4, 9), fill=1), d.rectangle((7, 2, 9, 9), fill=1), L(d, [(1, 10), (10, 10)], 2)),
    "magic_star_seek": lambda d: (d.ellipse((2, 2, 10, 10), outline=1), L(d, [(6, 1), (6, 3)], 1), L(d, [(6, 9), (6, 11)], 1), L(d, [(1, 6), (3, 6)], 1), L(d, [(9, 6), (11, 6)], 1), d.polygon([(6, 4), (8, 6), (6, 8), (4, 6)], fill=2)),
    "magic_void_burst": lambda d: (d.ellipse((4, 4, 8, 8), fill=1), [L(d, [a, b], 2) for a, b in [((6, 1), (6, 2)), ((6, 10), (6, 11)), ((1, 6), (2, 6)), ((10, 6), (11, 6)), ((2, 2), (3, 3)), ((9, 9), (10, 10)), ((2, 10), (3, 9)), ((9, 3), (10, 2))]]),
    "magic_bolt_pierce": lambda d: (d.rectangle((5, 2, 6, 10), fill=1), L(d, [(1, 6), (10, 6)], 2), L(d, [(8, 4), (10, 6), (8, 8)], 2)),
    "bow_laser": lambda d: (L(d, [(3, 1), (1, 4), (1, 8), (3, 11)], 1), L(d, [(3, 1), (3, 11)], 1), L(d, [(3, 6), (11, 6)], 2, 2)),
    "bow_ice": lambda d: (d.polygon([(1, 10), (9, 2), (11, 1), (10, 3), (2, 11)], fill=1), L(d, [(8, 3), (10, 2)], 2)),
    "bow_spirit": lambda d: (L(d, [(1, 10), (3, 6), (6, 4), (9, 4)], 1), d.polygon([(9, 2), (11, 4), (9, 6)], fill=2)),
    "bow_laser_linger": lambda d: (L(d, [(1, 6), (11, 6)], 2, 2), L(d, [(3, 2), (3, 4)], 1), L(d, [(6, 1), (6, 4)], 1), L(d, [(9, 2), (9, 4)], 1), L(d, [(4, 8), (4, 10)], 1), L(d, [(8, 8), (8, 10)], 1)),
    "bow_laser_mark": lambda d: (d.ellipse((2, 2, 10, 10), outline=1), d.ellipse((5, 5, 7, 7), fill=2), L(d, [(6, 1), (6, 2)], 1), L(d, [(6, 10), (6, 11)], 1)),
    "bow_triple": lambda d: (L(d, [(1, 6), (10, 6)], 2), L(d, [(2, 9), (9, 3)], 1), L(d, [(2, 3), (9, 9)], 1), L(d, [(8, 4), (10, 6), (8, 8)], 2)),
    "bow_ricochet": lambda d: (L(d, [(10, 1), (10, 11)], 1, 2), L(d, [(1, 2), (8, 6), (1, 10)], 2), L(d, [(1, 8), (1, 10), (3, 10)], 2)),
    "bow_plasma_split": lambda d: (d.ellipse((1, 4, 5, 8), fill=2), L(d, [(5, 6), (7, 6)], 1), L(d, [(7, 6), (10, 2)], 1), L(d, [(7, 6), (10, 10)], 1)),
    "move_double_dash": lambda d: chevrons(d, 2),
    "move_hit_dash": lambda d: (chevrons(d, 1), L(d, [(7, 3), (10, 9)], 2), L(d, [(10, 3), (7, 9)], 2)),
    "move_warp_echo": lambda d: (d.polygon([(3, 2), (5, 6), (3, 10), (1, 6)], outline=1), d.polygon([(8, 2), (10, 6), (8, 10), (6, 6)], fill=2)),
    "move_parry_mana": lambda d: (d.polygon([(2, 2), (10, 2), (10, 6), (6, 10), (2, 6)], fill=1), d.polygon([(6, 3), (8, 6), (6, 8), (4, 6)], fill=2)),
    "move_dash_cut": lambda d: (chevrons(d, 1), L(d, [(6, 10), (11, 2)], 2, 2)),
    "move_grapple_pull": lambda d: (L(d, [(2, 2), (2, 7), (4, 9), (6, 7)], 1), L(d, [(2, 2), (11, 2)], 2), L(d, [(9, 6), (6, 9)], 2)),
    # relics, dash modes and the passives (lead b3: every plate of the skill pages gets an icon)
    "relic_double_jump": lambda d: (L(d, [(2, 10), (5, 7), (8, 10)], 1), L(d, [(2, 6), (5, 3), (8, 6)], 2)),
    "relic_grapple": lambda d: (L(d, [(2, 10), (9, 3)], 1), L(d, [(7, 2), (10, 2), (10, 5)], 2)),
    "relic_glide": lambda d: (L(d, [(1, 5), (4, 3), (6, 5), (8, 3), (11, 5)], 2), L(d, [(6, 5), (6, 10)], 1)),
    "relic_ram": lambda d: (d.rectangle((2, 3, 6, 9), fill=1), L(d, [(7, 4), (10, 6), (7, 8)], 2)),
    "dash_dash": lambda d: chevrons(d, 1),
    "dash_blink": lambda d: (d.polygon([(6, 1), (9, 6), (6, 11), (3, 6)], outline=2), L(d, [(6, 4), (6, 8)], 1)),
    "dash_hook": lambda d: (L(d, [(3, 2), (3, 8), (5, 10), (8, 8)], 1), L(d, [(8, 8), (8, 6)], 2)),
    "dash_ram": lambda d: (L(d, [(2, 6), (8, 6)], 1, 3), L(d, [(9, 2), (9, 10)], 2)),
    "passive_ferrum_upgrade": lambda d: (L(d, [(3, 10), (9, 2)], 1, 2), d.polygon([(8, 7), (10, 9), (8, 11), (6, 9)], fill=2)),
    "passive_arcanum_upgrade": lambda d: (d.polygon([(6, 1), (9, 6), (9, 8), (8, 10), (4, 10), (3, 8), (3, 6)], fill=1), L(d, [(5, 6), (5, 8)], 2)),
    "passive_sagitta_upgrade": lambda d: (L(d, [(4, 1), (2, 4), (2, 8), (4, 11)], 1), L(d, [(4, 1), (4, 11)], 1), L(d, [(6, 6), (11, 6)], 2)),
}
EXTRA = [("relic_double_jump", "DOUBLE JUMP", "move"), ("relic_grapple", "GRAPPLE", "move"), ("relic_glide", "GLIDE", "move"), ("relic_ram", "RAMPART RAM", "move"),
         ("dash_dash", "DASH", "move"), ("dash_blink", "BLINK", "move"), ("dash_hook", "HOOK", "move"), ("dash_ram", "RAM", "move"),
         ("passive_ferrum_upgrade", "KEEN EDGE", "sword"), ("passive_arcanum_upgrade", "DEEP WELL", "magic"), ("passive_sagitta_upgrade", "STEADY HAND", "bow")]


def render(shape, page: str) -> Image.Image:
    mask = Image.new("L", (12, 12), 0)
    d = ImageDraw.Draw(mask)
    shape(d)
    m = mask.load()
    body = RAMPS[page]
    acc = GOLD if page == "move" else [body[1], body[2], body[3], WHITE]
    img = Image.new("RGBA", (12, 12), (0, 0, 0, 0))
    px = img.load()

    def on(x, y):
        return 0 <= x < 12 and 0 <= y < 12 and m[x, y] > 0

    for y in range(12):
        for x in range(12):
            v = m[x, y]
            if v == 0:
                continue
            if v == 3:  # a dark fill (the void's heart)
                px[x, y] = body[0]
                continue
            ramp = body if v == 1 else acc
            lit = not on(x - 1, y) or not on(x, y - 1)  # light from the top left
            dark = not on(x + 1, y) or not on(x, y + 1)
            px[x, y] = ramp[3] if lit and not dark else (ramp[1] if dark and not lit else ramp[2])
    for y in range(12):  # the 1 px ink outline
        for x in range(12):
            if m[x, y] == 0 and any(on(x + dx, y + dy) for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                px[x, y] = INK
    return img


def main() -> int:
    nodes = json.loads((ROOT / "data" / "skill_nodes.json").read_text(encoding="utf-8"))["nodes"]
    nodes = nodes + [{"id": i, "name": nm, "page": pg} for i, nm, pg in EXTRA]
    OUT.mkdir(parents=True, exist_ok=True)
    made = []
    for n in nodes:
        shape = SHAPES.get(n["id"])
        if shape is None:
            print("no shape for", n["id"])
            continue
        img = render(shape, n["page"])
        bad = {"#%02x%02x%02x" % p[:3] for p in img.getdata() if p[3] and "#%02x%02x%02x" % p[:3] not in ALLOWED}
        assert not bad, (n["id"], bad)
        img.save(OUT / f"{n['id']}.png")
        made.append((n["id"], n["name"], img))
    cols = 8
    rows = (len(made) + cols - 1) // cols
    sheet = Image.new("RGBA", (cols * 80, rows * 70), (26, 21, 38, 255))
    d = ImageDraw.Draw(sheet)
    for i, (nid, name, img) in enumerate(made):
        x, y = (i % cols) * 80, (i // cols) * 70
        sheet.paste(img, (x + 4, y + 4), img)
        big = img.resize((48, 48), Image.NEAREST)
        sheet.paste(big, (x + 20, y + 4), big)
        d.text((x + 2, y + 56), name[:13], fill=(248, 242, 224, 255))
    PROOF.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(PROOF)
    print(f"wrote {len(made)} icons to {OUT} and {PROOF}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
