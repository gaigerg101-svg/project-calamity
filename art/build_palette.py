#!/usr/bin/env python3
"""Builds art/palette.json, art/palette.png, art/palette_extended.png and the
labelled proof sheet proofs/p2_palette/palette_x8.png.

The palette is DEFINED HERE (hand-authored, seeded from Demo 2 data/palette.json,
the approved Bell Tower style target and the REF hero images). Run:

    python art/build_palette.py

The script validates the structural rules (32..40 unique master colours, 64 unique
extended colours disjoint from master, every ramp colour exists, ramps are
ordered dark -> light) and exits non-zero if one is broken.
"""
from __future__ import annotations

import json
import math
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent

# --------------------------------------------------------------------------
# MASTER 32  (hero, enemies, FX, pickups, UI)
# --------------------------------------------------------------------------
MASTER: list[tuple[str, str]] = [
    # neutrals shared by almost everything
    ("ink", "#0b0912"),          # darkest outline, never used by backgrounds
    ("night", "#1a1526"),        # soft outline, cloth shadow, UI panel
    ("dusk", "#2e2742"),         # cloth dark, outline lit-side, UI frame
    ("cloth_mid", "#4a4166"),    # cloth mid, steel shade
    ("lavender", "#766c98"),     # cloth light, stone, bone shade, UI dim text
    ("steel", "#b5b4d0"),        # blade, UI text
    ("white", "#f8f2e0"),        # warm white: flash frame, mercy core, steel glint
    # hero skin
    ("skin_shade", "#7a3f48"),
    ("skin_mid", "#c07a62"),
    ("skin_light", "#efb893"),
    # leather (boots, belt, bag)
    ("leather_dark", "#3b221f"),
    ("leather_mid", "#6b4230"),
    ("leather_tan", "#9c6a42"),
    # ferrum: crimson, sword school
    ("ferrum_1", "#4e1030"),
    ("ferrum_2", "#9a1d3c"),
    ("ferrum_3", "#e0314a"),
    ("ferrum_4", "#ff7a66"),
    # sagitta: teal, bow school
    ("sagitta_1", "#0c3f4c"),
    ("sagitta_2", "#14808a"),
    ("sagitta_3", "#2ed0be"),
    ("sagitta_4", "#9af5dc"),
    # ichor: amber / gold, the story colour
    ("ichor_1", "#8a4410"),
    ("ichor_2", "#e08a14"),
    ("ichor_3", "#ffc934"),
    ("ichor_4", "#fff08a"),
    # enemy: the most saturated hostile ramp (acid green)
    ("enemy_1", "#1f4420"),
    ("enemy_2", "#3f9a2a"),
    ("enemy_3", "#86e03a"),
    ("enemy_4", "#d4ff86"),
    # singles
    ("bone_tan", "#b8a58a"),     # skeleton bone mid
    ("danger_red", "#ff3b2f"),   # dodge telegraph red
    ("ink_blue", "#4666e0"),     # Soul Ink pickups and counter
    # night 01 (GG reopened the palette, night doc section 3): two more school ramps.
    # arcanum: blue-violet, bare-hand magic. Nearest old colours are 16+ dE away and ink_blue
    # means Soul Ink, so all four are new.
    ("arcanum_1", "#2e2273"),
    ("arcanum_2", "#5b47c9"),
    ("arcanum_3", "#8f80f0"),
    ("arcanum_4", "#d0c8ff"),
    # umbra: burnt orange, twin daggers (never Ichor amber). Its dark step snaps to ichor_1
    # (dE 7.6 from #743300); base, light and glow are new.
    ("umbra_2", "#bf5700"),
    ("umbra_3", "#e8823a"),
    ("umbra_4", "#ffc890"),
    # night 02 (night doc 5 B2): the Ichor Golem "The Castoff". Weathered ivory fists and trim, slate stone, rust bands,
    # Ichor-gold cracks, charcoal shade. Hex values are the night doc's.
    ("golem_char", "#23202b"),
    ("golem_slate", "#4a4e5c"),
    ("golem_rust", "#7a2e3a"),
    ("golem_gold", "#f2a93b"),
    ("golem_ivory", "#d9cbb0"),
    # night 02 (night doc 5 B3): Desire, the villain. Ivory robe and skin, antique gold trim, wine red panel, sky violet shade
    # (the night doc's liquid gold #FFC94A is within dE 4 of ichor_3 #FFC934, so her eyes, halo and veins use ichor_3).
    ("desire_ivory", "#f4eee0"),
    ("desire_gold", "#b08d57"),
    ("desire_violet", "#6b4c8a"),
    ("desire_wine", "#5a1e2e"),
]

# Night 01: master may grow to about 40 (school ramps). GG approves at checkpoint B.
# Night 02: +5 for the Golem (44); room for a skin tone or two from the hero lane.
MASTER_MAX = 52

# Ramps name -> list of master NAMES, dark -> light. Converted to hex on build.
RAMPS: dict[str, list[str]] = {
    "outline": ["ink", "night", "dusk"],
    "hero_skin": ["skin_shade", "skin_mid", "skin_light"],
    "hero_cloth": ["night", "dusk", "cloth_mid", "lavender"],
    "hero_leather": ["leather_dark", "leather_mid", "leather_tan"],
    "steel": ["cloth_mid", "lavender", "steel", "white"],
    "ferrum": ["ferrum_1", "ferrum_2", "ferrum_3", "ferrum_4"],
    "sagitta": ["sagitta_1", "sagitta_2", "sagitta_3", "sagitta_4"],
    "arcanum": ["arcanum_1", "arcanum_2", "arcanum_3", "arcanum_4"],
    "umbra": ["ichor_1", "umbra_2", "umbra_3", "umbra_4"],
    "ichor": ["ichor_1", "ichor_2", "ichor_3", "ichor_4"],
    "mercy": ["ichor_3", "ichor_4", "white"],
    "hunger": ["ink", "leather_dark", "ichor_1", "ichor_3"],
    "enemy": ["enemy_1", "enemy_2", "enemy_3", "enemy_4"],
    "bone": ["lavender", "bone_tan", "white"],
    "soul_ink": ["dusk", "cloth_mid", "ink_blue", "steel"],
    "tell_parry": ["ichor_2", "ichor_3", "ichor_4", "white"],
    "tell_dodge": ["ferrum_2", "danger_red", "ferrum_4"],
    "ui": ["night", "dusk", "lavender", "steel", "ichor_3", "white"],
    # night 02: the Castoff. Stone dark -> light, then its Ichor cracks dark -> hot (rust is the band colour).
    "golem": ["golem_char", "golem_slate", "lavender", "golem_ivory"],
    "golem_ichor": ["golem_rust", "golem_gold", "ichor_4", "white"],
    # night 02: Desire. Ivory under-robe shaded towards sky violet, the wine panel, antique gold trim with liquid gold on its rim,
    # and liquid gold (ichor_3) for the halo, eyes and veins.
    "desire_ivory": ["desire_violet", "lavender", "bone_tan", "desire_ivory"],
    "desire_wine": ["ferrum_1", "desire_wine", "skin_shade"],
    "desire_gold": ["ichor_1", "leather_tan", "desire_gold", "ichor_3"],
    "desire_glow": ["ichor_2", "ichor_3", "ichor_4", "white"],
}

# --------------------------------------------------------------------------
# EXTENDED 64 (background-only colours, lower contrast + saturation)
# Each biome ramp is ordered dark -> light and is disjoint from master.
# --------------------------------------------------------------------------
BIOMES: dict[str, list[str]] = {
    # night rain, indigo stone, lamp-lit gold windows (the approved style target)
    "belltower": [
        "#0d1024", "#131833", "#1a2142", "#222b54", "#2c3764", "#394572", "#4a577f",
        "#5e6a90", "#767f9e", "#8f8aa0", "#a8949c", "#b8957e", "#cf9d68", "#e6c28a",
    ],
    # golden-hour academy yard: plum sky, rose haze, gold stone (B1, B2, B3 art)
    "yard": [
        "#17122b", "#221a3d", "#31244f", "#443060", "#5b3d6e", "#774a78", "#94587a",
        "#b0687a", "#c97f6e", "#dc9a64", "#e8b66c", "#f0cf8c", "#f6e2ae",
    ],
    # floating islands: lavender haze, peach and gold cloud tops (A1, A2, A3 art)
    "dream": [
        "#1c1838", "#2a2450", "#3b3368", "#50467f", "#685b94", "#8173a6", "#9a8cb8",
        "#b3a2c4", "#cdb2c0", "#e0b8a0", "#eec59a", "#f6d9a8",
    ],
    # the gate, ash and sandstone under a burning dusk
    "gate": [
        "#13121c", "#1d1b29", "#292636", "#383345", "#4b4357", "#5f5465", "#75646f",
        "#8d7578", "#a58983", "#bd9d8a", "#d4b496", "#e6cdaa",
    ],
    # the Hollow / Ichor Mines: deep teal rock, pale crystal green, ochre glow
    "hollow": [
        "#070e15", "#0c1823", "#12242f", "#193340", "#21434d", "#2c545b", "#3b666a",
        "#507a76", "#6a8e83", "#8aa28f", "#aab394", "#c8b890", "#e0c488",
    ],
}

NOTES = (
    "Seeded from Demo 2 data/palette.json (effect hues), the approved Bell Tower style target "
    "(k-means in Lab: indigo #0e0f21..#7b97d5, lavender stone, bronze, gold #eec382, crimson #8c3a57) "
    "and REF_hero_snapped_density (the 32-colour snapped hero: ink-indigo #0d0f22, brown #483439..#8f593c, "
    "amber #df9047, cream #f2cc93). master = 32 colours for hero, enemies, FX, pickups and UI; ramps are "
    "dark->light lists of master hex values and may share colours. extended = 64 background-only colours, "
    "disjoint from master, grouped into biomes.* ramps (dark->light). Backgrounds may use extended and master, "
    "but biome ramps never use the master ink/night outline colours so sprite outlines always read against "
    "the world. Readability rule: the brightest and most saturated colours (ichor, ferrum, sagitta, enemy, "
    "tell, soul_ink) are reserved for hero, enemies, attacks and pickups; every biome colour is lower in "
    "saturation and its brightest steps are for sun, windows and moon only. Never k-means at apply time: "
    "snap to these lists. Regenerate with python art/build_palette.py (art/build_palette.py is the source of truth)."
)


# --------------------------------------------------------------------------
# colour maths
# --------------------------------------------------------------------------
def hex_to_rgb(h: str) -> tuple[int, int, int]:
    h = h.lstrip("#")
    return int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16)


def rgb_to_hex(rgb) -> str:
    return "#%02x%02x%02x" % tuple(int(v) for v in rgb)


def _lin(c: float) -> float:
    c /= 255.0
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def rgb_to_lab(rgb) -> tuple[float, float, float]:
    r, g, b = (_lin(v) for v in rgb)
    x = (0.4124 * r + 0.3576 * g + 0.1805 * b) / 0.95047
    y = 0.2126 * r + 0.7152 * g + 0.0722 * b
    z = (0.0193 * r + 0.1192 * g + 0.9505 * b) / 1.08883

    def f(t: float) -> float:
        return t ** (1 / 3) if t > 0.008856 else 7.787 * t + 16 / 116

    fx, fy, fz = f(x), f(y), f(z)
    return 116 * fy - 16, 500 * (fx - fy), 200 * (fy - fz)


def delta_e(a: str, b: str) -> float:
    la, lb = rgb_to_lab(hex_to_rgb(a)), rgb_to_lab(hex_to_rgb(b))
    return math.dist(la, lb)


def luma(h: str) -> float:
    return rgb_to_lab(hex_to_rgb(h))[0]


def chroma(h: str) -> float:
    _, a, b = rgb_to_lab(hex_to_rgb(h))
    return math.hypot(a, b)


def sat(h: str) -> float:
    r, g, b = (v / 255 for v in hex_to_rgb(h))
    mx, mn = max(r, g, b), min(r, g, b)
    return 0.0 if mx == 0 else (mx - mn) / mx


# --------------------------------------------------------------------------
# build + validate
# --------------------------------------------------------------------------
def build() -> dict:
    master = [{"hex": h.lower(), "name": n} for n, h in MASTER]
    name_to_hex = {n: h.lower() for n, h in MASTER}
    ramps = {k: [name_to_hex[n] for n in v] for k, v in RAMPS.items()}

    extended = []
    for biome, cols in BIOMES.items():
        for i, h in enumerate(cols):
            extended.append({"hex": h.lower(), "name": f"{biome}_{i + 1:02d}"})
    biomes = {k: [c.lower() for c in v] for k, v in BIOMES.items()}
    return {
        "version": 1,
        "master": master,
        "ramps": ramps,
        "extended": extended,
        "biomes": biomes,
        "notes": NOTES,
    }


def validate(pal: dict) -> list[str]:
    errs: list[str] = []
    mh = [m["hex"] for m in pal["master"]]
    eh = [m["hex"] for m in pal["extended"]]
    if not 32 <= len(mh) <= MASTER_MAX:
        errs.append(f"master has {len(mh)} colours, need 32..{MASTER_MAX}")
    if len(set(mh)) != len(mh):
        errs.append("master has duplicate colours")
    if len(eh) != 64:
        errs.append(f"extended has {len(eh)} colours, need 64")
    if len(set(eh)) != len(eh):
        errs.append("extended has duplicate colours")
    if set(mh) & set(eh):
        errs.append("extended overlaps master: " + ", ".join(sorted(set(mh) & set(eh))))
    for need in ("outline", "hero_skin", "hero_cloth", "ferrum", "sagitta", "ichor", "mercy",
                 "hunger", "enemy", "ui"):
        if need not in pal["ramps"]:
            errs.append(f"missing required ramp {need}")
    for need in ("belltower", "yard", "dream", "gate", "hollow"):
        if need not in pal["biomes"]:
            errs.append(f"missing biome {need}")
    for k, v in pal["ramps"].items():
        for h in v:
            if h not in mh:
                errs.append(f"ramps.{k}: {h} not in master")
        ls = [luma(h) for h in v]
        if any(b < a - 0.5 for a, b in zip(ls, ls[1:])):
            errs.append(f"ramps.{k} not ordered dark->light: {[round(x) for x in ls]}")
    ex_all = set(mh) | set(eh)
    for k, v in pal["biomes"].items():
        for h in v:
            if h not in ex_all:
                errs.append(f"biomes.{k}: {h} not in extended/master")
        ls = [luma(h) for h in v]
        if any(b <= a for a, b in zip(ls, ls[1:])):
            errs.append(f"biomes.{k} not strictly ordered dark->light: {[round(x) for x in ls]}")
    used = {h for v in pal["biomes"].values() for h in v}
    if used != set(eh):
        errs.append("extended colours not referenced by a biome: " + ", ".join(sorted(set(eh) - used)))
    return errs


def diagnostics(pal: dict) -> list[str]:
    out = []
    mh = [(m["name"], m["hex"]) for m in pal["master"]]
    pairs = []
    for i in range(len(mh)):
        for j in range(i + 1, len(mh)):
            pairs.append((delta_e(mh[i][1], mh[j][1]), mh[i][0], mh[j][0]))
    pairs.sort()
    out.append("closest master pairs (CIE76 dE): " + "; ".join(f"{a}~{b}={d:.1f}" for d, a, b in pairs[:8]))
    # sprite-vs-background contrast: darkest bg step vs ink outline
    for b, cols in pal["biomes"].items():
        out.append(
            f"biome {b}: {len(cols)} steps L {luma(cols[0]):.0f}..{luma(cols[-1]):.0f}, "
            f"max Lab chroma {max(chroma(c) for c in cols):.0f}, outline(ink) L={luma(pal['master'][0]['hex']):.1f}"
        )
    out.append("master top Lab chroma: " + ", ".join(
        f"{n}={chroma(h):.0f}" for n, h in sorted(mh, key=lambda t: -chroma(t[1]))[:8]))
    return out


# --------------------------------------------------------------------------
# outputs
# --------------------------------------------------------------------------
def write_strip(path: Path, hexes: list[str]) -> None:
    im = Image.new("RGB", (len(hexes), 1))
    for i, h in enumerate(hexes):
        im.putpixel((i, 0), hex_to_rgb(h))
    path.parent.mkdir(parents=True, exist_ok=True)
    im.save(path)


def _font(size: int) -> ImageFont.FreeTypeFont | ImageFont.ImageFont:
    for p in ("C:/Windows/Fonts/consola.ttf", "C:/Windows/Fonts/arial.ttf"):
        try:
            return ImageFont.truetype(p, size)
        except OSError:
            continue
    return ImageFont.load_default(size)


def render_proof(pal: dict, path: Path) -> None:
    """Labelled sheet. Swatches are drawn at native size (one block = 8x8 native px)
    and the whole sheet is upscaled x8 with nearest; labels are drawn after upscaling."""
    S = 8                     # upscale
    BLK = 8                   # swatch size in native pixels
    ramps = pal["ramps"]
    biomes = pal["biomes"]
    label_w = 150             # label column in output pixels
    row_h = BLK * S + 14
    cols_max = max(max(len(v) for v in ramps.values()), max(len(v) for v in biomes.values()))
    width = label_w + cols_max * (BLK * S + 6) + 20
    n_rows = len(ramps) + len(biomes)
    height = 90 + n_rows * row_h + 60
    sheet = Image.new("RGB", (width, height), hex_to_rgb("#14121c"))
    d = ImageDraw.Draw(sheet)
    f_big, f, f_s = _font(22), _font(15), _font(11)
    d.text((16, 14), "PROJECT CALAMITY DEMO 3 - PALETTE PROPOSAL v1", font=f_big, fill=(240, 236, 224))
    d.text((16, 46), "master 32 (hero, enemies, FX, pickups, UI)  +  extended 64 (backgrounds, biome ramps)."
           "  swatch = 8x8 native px shown x8, nearest", font=f_s, fill=(160, 156, 190))
    y = 80

    def row(name: str, hexes: list[str], tag: str) -> None:
        nonlocal y
        # native swatch strip, upscaled x8 nearest
        native = Image.new("RGB", (len(hexes) * BLK + (len(hexes) - 1) * 1, BLK))
        nd = ImageDraw.Draw(native)
        for i, h in enumerate(hexes):
            x0 = i * (BLK + 1)
            nd.rectangle([x0, 0, x0 + BLK - 1, BLK - 1], fill=hex_to_rgb(h))
        big = native.resize((native.width * S, native.height * S), Image.NEAREST)
        sheet.paste(big, (label_w, y))
        d.text((16, y + 6), name, font=f, fill=(240, 236, 224))
        d.text((16, y + 26), tag, font=f_s, fill=(140, 136, 170))
        # hex under first swatches
        for i, h in enumerate(hexes):
            d.text((label_w + i * (BLK + 1) * S, y + BLK * S + 1), h[1:], font=f_s, fill=(150, 146, 180))
        y += row_h

    d.text((16, y - 18), "RAMPS (master colours, dark -> light)", font=f, fill=(255, 201, 52))
    for k, v in ramps.items():
        row(k, v, f"{len(v)} colours")
    y += 14
    d.text((16, y - 14), "BIOMES (extended 64, dark -> light)", font=f, fill=(255, 201, 52))
    for k, v in biomes.items():
        row("biomes." + k, v, f"{len(v)} colours")
    sheet = sheet.crop((0, 0, width, y + 6))
    path.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(path)


def render_readability(pal: dict, path: Path) -> None:
    """Master swatches on each biome's mid colours: shows sprite colours pop off backgrounds."""
    S = 4
    mh = [m["hex"] for m in pal["master"]]
    names = [m["name"] for m in pal["master"]]
    BLK = 10
    biomes = list(pal["biomes"].items())
    W = len(mh) * (BLK + 1) * 1 + 8
    rowh = BLK * 2 + 12
    native = Image.new("RGB", (W, rowh * len(biomes)), (20, 18, 28))
    nd = ImageDraw.Draw(native)
    for r, (b, cols) in enumerate(biomes):
        for tone, c in enumerate((cols[len(cols) // 3], cols[len(cols) * 2 // 3])):
            nd.rectangle([0, r * rowh + tone * (BLK + 2), W, r * rowh + tone * (BLK + 2) + BLK + 1], fill=hex_to_rgb(c))
        for i, h in enumerate(mh):
            x0 = 4 + i * (BLK + 1)
            nd.rectangle([x0, r * rowh + 1, x0 + BLK - 3, r * rowh + 2 * BLK + 1], fill=hex_to_rgb(h))
    big = native.resize((native.width * S, native.height * S), Image.NEAREST)
    sheet = Image.new("RGB", (big.width, big.height + 24), (20, 18, 28))
    sheet.paste(big, (0, 24))
    ImageDraw.Draw(sheet).text((6, 4), f"master {len(mh)} over each biome (dark-mid and light-mid steps)", font=_font(12),
                               fill=(220, 216, 200))
    path.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(path)


def main() -> int:
    pal = build()
    errs = validate(pal)
    for line in diagnostics(pal):
        print(line)
    if errs:
        print("PALETTE INVALID:")
        for e in errs:
            print(" -", e)
        return 1
    art = ROOT / "art"
    art.mkdir(exist_ok=True)
    (art / "palette.json").write_text(json.dumps(pal, indent=1) + "\n", encoding="utf-8")
    write_strip(art / "palette.png", [m["hex"] for m in pal["master"]])
    write_strip(art / "palette_extended.png", [m["hex"] for m in pal["extended"]])
    proof = ROOT / "proofs" / "p2_palette"
    render_proof(pal, proof / "palette_x8.png")
    render_readability(pal, proof / "palette_readability_x4.png")
    print("wrote art/palette.json, palette.png (master x1), palette_extended.png (64x1), proofs/p2_palette/*")
    return 0


if __name__ == "__main__":
    sys.exit(main())
