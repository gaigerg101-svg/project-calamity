"""Run 09 lane C (C2): the Grimoire UI art kit, drawn in code with palette colours only (our own art; no Kenney Pixel UI
pack is on this machine, so nothing is recoloured from it).

  python tools/ui/build_ui_kit.py

Writes assets/ui/kit/*.png (1 image px = 1 game px, alpha 0/255) and a look sheet at 1x and 3x for the lead:
  proofs/r9c/ui_kit_sheet_1x.png, proofs/r9c/ui_kit_sheet_3x.png (v1, the first flat pass, kept as *_v1.png)
Checks it prints: 0 off-palette pixels, alpha only 0/255, the three button states differ by >= 15 % in greyscale value.

v2 look (lead, 9 Nov: "too plain, code boxes"): it is a Grimoire, so leather, parchment and gold leaf.
  * Panels: ink outline, a 3 px leather binding (tan light top/left, dark bottom/right), gold-leaf corner caps, a 1 px inner gold
    line, then a night page with an ordered-dither (Bayer 4x4) grain of dusk.
  * Buttons: raised: 1 px light top/left, 1 px dark bottom/right, an inner border line, a face with a lighter top row.
    Pressed is sunk (the face drops 1 px, no light edge).
  * Slots: sunk (dark top/left, light bottom/right), a dithered face. Selected = gold bevel + gold corner caps.
  * Tabs: book tabs: a leather ear, a parchment face when open (gold-leaf top edge), leather when shut (2 px lower).
"""
from __future__ import annotations

import json
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "ui" / "kit"
PROOF = ROOT / "proofs" / "r9c"
PAL = json.loads((ROOT / "art" / "palette.json").read_text(encoding="utf-8"))
MASTER = {c["name"]: c["hex"] for c in PAL["master"]}
ALLOWED = {c["hex"].lower() for c in PAL["master"]} | {c["hex"].lower() for c in PAL["extended"]}
BAYER4 = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]


def rgb(name: str) -> tuple[int, int, int, int]:
    h = MASTER[name].lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), 255)


INK, NIGHT, DUSK, MID, LAV, STEEL, WHITE = (rgb(n) for n in ("ink", "night", "dusk", "cloth_mid", "lavender", "steel", "white"))
G1, G2, G3, G4 = (rgb(n) for n in ("ichor_1", "ichor_2", "ichor_3", "ichor_4"))
L1, L2, L3 = rgb("leather_dark"), rgb("leather_mid"), rgb("leather_tan")
PARCH, PARCH_HI = rgb("bone_tan"), rgb("golem_ivory")
CLEAR = (0, 0, 0, 0)


def dither(im: Image.Image, box: tuple[int, int, int, int], base, grain, level: int) -> None:
    """Fill box (x0, y0, x1, y1 inclusive) with base, and grain where the Bayer 4x4 value is under level (0..16)."""
    x0, y0, x1, y1 = box
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            im.putpixel((x, y), grain if BAYER4[y % 4][x % 4] < level else base)


def bevel(im: Image.Image, x0: int, y0: int, x1: int, y1: int, light, dark) -> None:
    """1 px ring: light on top/left, dark on bottom/right."""
    d = ImageDraw.Draw(im)
    d.line([(x0, y0), (x1 - 1, y0)], fill=light)
    d.line([(x0, y0), (x0, y1 - 1)], fill=light)
    d.line([(x0 + 1, y1), (x1, y1)], fill=dark)
    d.line([(x1, y0 + 1), (x1, y1)], fill=dark)


def round_corners(im: Image.Image) -> None:
    w, h = im.size
    for x, y in ((0, 0), (w - 1, 0), (0, h - 1), (w - 1, h - 1)):
        im.putpixel((x, y), CLEAR)


def gold_caps(im: Image.Image, inset: int = 1, arm: int = 4) -> None:
    """Gold-leaf L caps on the four corners: bright on the outer edge, a dark gold shade inside it."""
    w, h = im.size
    for cx, cy, sx, sy in ((inset, inset, 1, 1), (w - 1 - inset, inset, -1, 1), (inset, h - 1 - inset, 1, -1), (w - 1 - inset, h - 1 - inset, -1, -1)):
        for i in range(arm):
            im.putpixel((cx + sx * i, cy), G3 if i else G4)
            im.putpixel((cx, cy + sy * i), G3 if i else G4)
            if i < arm - 1:
                im.putpixel((cx + sx * (i + 1), cy + sy), G1)
                im.putpixel((cx + sx, cy + sy * (i + 1)), G1)
        im.putpixel((cx + sx, cy + sy), G2)


def panel(dark: bool = False) -> Image.Image:
    """9-slice panel source 32x32, margins 8 px: leather binding, gold caps, inner gold line, dithered page."""
    w = h = 32
    im = Image.new("RGBA", (w, h), INK)
    d = ImageDraw.Draw(im)
    d.rectangle([1, 1, w - 2, h - 2], fill=L2)
    bevel(im, 1, 1, w - 2, h - 2, L3, L1)
    bevel(im, 3, 3, w - 4, h - 4, L1, L3)
    d.rectangle([4, 4, w - 5, h - 5], fill=G1)
    d.line([(4, 4), (w - 6, 4)], fill=G2)
    d.line([(4, 4), (4, h - 6)], fill=G2)
    if dark:
        dither(im, (5, 5, w - 6, h - 6), INK, NIGHT, 3)
    else:
        dither(im, (5, 5, w - 6, h - 6), NIGHT, DUSK, 2)
    round_corners(im)
    gold_caps(im)
    return im


def slot(state: str) -> Image.Image:
    """Item slot 22x22 (a 16x16 icon sits at 3,3), sunk into the page."""
    w = h = 22
    im = Image.new("RGBA", (w, h), INK)
    if state == "normal":
        bevel(im, 1, 1, w - 2, h - 2, INK, MID)
        dither(im, (2, 2, w - 3, h - 3), NIGHT, DUSK, 4)
    elif state == "hover":
        bevel(im, 1, 1, w - 2, h - 2, MID, STEEL)
        dither(im, (2, 2, w - 3, h - 3), DUSK, MID, 4)
    elif state == "selected":
        bevel(im, 1, 1, w - 2, h - 2, G1, G4)
        dither(im, (2, 2, w - 3, h - 3), NIGHT, DUSK, 4)
        gold_caps(im, 0, 3)
    elif state == "locked":
        bevel(im, 1, 1, w - 2, h - 2, INK, NIGHT)
        dither(im, (2, 2, w - 3, h - 3), INK, NIGHT, 6)
        for i in range(3, 19):
            im.putpixel((i, 10), DUSK if (i // 2) % 2 == 0 else MID)
            im.putpixel((i, 11), INK if (i // 2) % 2 == 0 else DUSK)
    else:
        raise ValueError(state)
    if state != "selected":
        round_corners(im)
    return im


def button(state: str, gold: bool = False) -> Image.Image:
    """9-slice button source 16x14, margins 4 px."""
    w, h = 16, 14
    if gold:
        face, top, light, dark, sunk_face = G2, G3, G4, G1, G1
        if state == "hover":
            face, top, light, dark = G4, WHITE, WHITE, G3
    else:
        face, top, light, dark, sunk_face = MID, LAV, STEEL, DUSK, NIGHT
        if state == "hover":
            face, top, light, dark = STEEL, WHITE, WHITE, LAV
        if state == "disabled":
            face, top, light, dark = NIGHT, NIGHT, DUSK, INK
    im = Image.new("RGBA", (w, h), CLEAR)
    d = ImageDraw.Draw(im)
    if state == "pressed":
        d.rectangle([0, 1, w - 1, h - 1], fill=INK)
        bevel(im, 1, 2, w - 2, h - 2, INK, dark if not gold else G2)
        d.rectangle([2, 3, w - 3, h - 3], fill=sunk_face)
    else:
        d.rectangle([0, 0, w - 1, h - 2], fill=INK)
        d.line([(1, h - 1), (w - 2, h - 1)], fill=INK)
        bevel(im, 1, 1, w - 2, h - 3, light, dark)
        d.rectangle([2, 2, w - 3, h - 4], fill=face)
        d.line([(2, 2), (w - 3, 2)], fill=top)
    round_corners(im)
    return im


def ichor_icon() -> Image.Image:
    """Hand-drawn Ichor drop, 7x9: the HUD counter and prices use it."""
    rows = ["...o...", "..o3o..", ".o334o.", ".o3343o", "o32343o", "o22333o", "o12223o", ".o112o.", "..ooo.."]
    cmap = {"o": INK, "1": G1, "2": G2, "3": G3, "4": G4}
    im = Image.new("RGBA", (7, 9), CLEAR)
    for y, r in enumerate(rows):
        for x, ch in enumerate(r):
            if ch in cmap:
                im.putpixel((x, y), cmap[ch])
    return im


def tab(state: str) -> Image.Image:
    """Book tab 34x14: a leather ear. Open = parchment face with a gold-leaf top edge, joined to the page below (no bottom line).
    Shut = leather face, 2 px lower."""
    w, h = 34, 14
    im = Image.new("RGBA", (w, h), CLEAR)
    d = ImageDraw.Draw(im)
    y0 = 0 if state == "open" else 2
    d.rectangle([1, y0, w - 2, h - 1], fill=INK)
    d.rectangle([0, y0 + 1, w - 1, h - 1], fill=INK)
    d.rectangle([1, y0 + 1, w - 2, h - 1], fill=L2)
    d.line([(2, y0 + 1), (w - 3, y0 + 1)], fill=L3)
    d.line([(1, y0 + 2), (1, h - 1)], fill=L3)
    d.line([(w - 2, y0 + 2), (w - 2, h - 1)], fill=L1)
    if state == "open":
        d.rectangle([3, y0 + 3, w - 4, h - 1], fill=PARCH)
        d.line([(3, y0 + 3), (w - 4, y0 + 3)], fill=PARCH_HI)
        d.line([(3, y0 + 2), (w - 4, y0 + 2)], fill=G3)
        im.putpixel((3, y0 + 2), G4)
    else:
        dither(im, (3, y0 + 3, w - 4, h - 2), L1, L2, 6)
        d.line([(1, h - 1), (w - 2, h - 1)], fill=INK)
    return im


def value(c: tuple[int, int, int, int]) -> float:
    return (0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2]) / 255.0


def mean_value(im: Image.Image) -> float:
    px = [p for p in im.get_flattened_data() if p[3] == 255]
    return sum(value(p) for p in px) / len(px)


def main() -> int:
    OUT.mkdir(parents=True, exist_ok=True)
    PROOF.mkdir(parents=True, exist_ok=True)
    parts: dict[str, Image.Image] = {
        "panel_9s": panel(), "panel_dark_9s": panel(dark=True),
        "slot_normal": slot("normal"), "slot_hover": slot("hover"), "slot_selected": slot("selected"), "slot_locked": slot("locked"),
        "button_normal_9s": button("normal"), "button_hover_9s": button("hover"), "button_pressed_9s": button("pressed"),
        "button_disabled_9s": button("disabled"),
        "button_gold_normal_9s": button("normal", True), "button_gold_hover_9s": button("hover", True),
        "button_gold_pressed_9s": button("pressed", True),
        "tab_open": tab("open"), "tab_closed": tab("closed"),
        "ichor_icon": ichor_icon(),
    }
    bad = 0
    for name, im in parts.items():
        for p in im.get_flattened_data():
            if p[3] not in (0, 255):
                bad += 1
            elif p[3] == 255 and "#%02x%02x%02x" % p[:3] not in ALLOWED:
                bad += 1
        im.save(OUT / f"{name}.png")
    print(f"{len(parts)} parts in {OUT.relative_to(ROOT)}; off-palette or half-alpha pixels: {bad}")
    ok = bad == 0
    for fam in ("button", "button_gold"):
        states = [s for s in ("normal", "hover", "pressed") if f"{fam}_{s}_9s" in parts]
        vals = {s: mean_value(parts[f"{fam}_{s}_9s"]) for s in states}
        diffs = [abs(vals[a] - vals[b]) for i, a in enumerate(states) for b in states[i + 1:]]
        print(f"{fam}: mean greyscale value " + ", ".join(f"{s} {v:.3f}" for s, v in vals.items()) + f"; smallest gap {min(diffs):.3f} (want >= 0.15)")
        ok = ok and min(diffs) >= 0.15
    pad = 4
    w = sum(im.width + pad for im in parts.values()) + pad
    h = max(im.height for im in parts.values()) + 2 * pad
    sheet = Image.new("RGBA", (w, h), rgb("dusk"))
    x = pad
    for im in parts.values():
        sheet.alpha_composite(im, (x, pad))
        x += im.width + pad
    sheet.save(PROOF / "ui_kit_sheet_1x.png")
    sheet.resize((w * 3, h * 3), Image.NEAREST).save(PROOF / "ui_kit_sheet_3x.png")
    print("order on the sheet: " + ", ".join(parts))
    print("RESULT", "PASS" if ok else "FAIL")
    return 0 if ok else 1


if __name__ == "__main__":
    raise SystemExit(main())
