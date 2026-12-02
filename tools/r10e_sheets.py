#!/usr/bin/env python3
"""Run 10 lane E: sheets for the critic from proofs/r10/e/raw (tools/r10e_room_stills.gd).
  motes_pick.png         the 3 ambient candidates (dust, arcane, embers) in the combat lab, a 240 x 120 crop round the hero at 3x
  <room>_compare.png     before (left) / after (right) at 1x, and under them the 3x crops round the hero
  laser_glow.png         the bow laser before / after (light spill), 1x
  python tools/r10e_sheets.py
"""
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
RAW = ROOT / "proofs" / "r10" / "e" / "raw"
OUT = ROOT / "proofs" / "r10" / "e"
BG = (12, 10, 18)
TXT = (248, 242, 224)


def label(im: Image.Image, text: str) -> Image.Image:
    out = Image.new("RGB", (im.width, im.height + 18), BG)
    ImageDraw.Draw(out).text((6, 3), text, fill=TXT)
    out.paste(im, (0, 18))
    return out


def row(ims: list[Image.Image], gap: int = 8) -> Image.Image:
    w = sum(i.width for i in ims) + gap * (len(ims) - 1)
    h = max(i.height for i in ims)
    out = Image.new("RGB", (w, h), BG)
    x = 0
    for i in ims:
        out.paste(i, (x, 0))
        x += i.width + gap
    return out


def col(ims: list[Image.Image], gap: int = 8) -> Image.Image:
    w = max(i.width for i in ims)
    h = sum(i.height for i in ims) + gap * (len(ims) - 1)
    out = Image.new("RGB", (w, h), BG)
    y = 0
    for i in ims:
        out.paste(i, (0, y))
        y += i.height + gap
    return out


def x3(im: Image.Image) -> Image.Image:
    return im.resize((im.width * 3, im.height * 3), Image.NEAREST)


def main() -> None:
    names = {"dust": "A DUST  bone / grey motes drifting down-sideways", "arcane": "B ARCANE  violet motes rising, twinkling",
             "embers": "C EMBERS  orange sparks rising, flickering"}
    ms = []
    for k in ["dust", "arcane", "embers"]:
        p = RAW / f"motes_{k}.png"
        if p.exists():
            ms.append(label(x3(Image.open(p).convert("RGB").crop((20, 190, 260, 330))), names[k] + "  (game px x3)"))
    if ms:
        col(ms).save(OUT / "motes_pick.png")
    for room in ["movement_lab", "combat_lab", "rain_room", "bright_room", "pitch_room"]:
        b, a = RAW / f"{room}_before.png", RAW / f"{room}_after.png"
        if not (b.exists() and a.exists()):
            continue
        top = row([label(Image.open(b).convert("RGB"), f"{room} BEFORE (1x)"), label(Image.open(a).convert("RGB"), f"{room} AFTER (1x)")])
        cb, ca = OUT / f"{room}_before_hero3x.png", OUT / f"{room}_after_hero3x.png"
        parts = [top]
        if cb.exists() and ca.exists():
            parts.append(row([label(Image.open(cb).convert("RGB"), "before x3"), label(Image.open(ca).convert("RGB"), "after x3")]))
        col(parts).save(OUT / f"{room}_compare.png")
    lb, la = RAW / "combat_lab_before_laser.png", RAW / "combat_lab_after_laser.png"
    if lb.exists() and la.exists():
        col([label(Image.open(lb).convert("RGB"), "bow laser BEFORE: a flat line"), label(Image.open(la).convert("RGB"), "bow laser AFTER: banded teal light spill on the wall, floor and dummies")]).save(OUT / "laser_glow.png")
    iris = sorted(RAW.glob("iris_*.png"))
    if iris:
        cells = [label(x3(Image.open(p).convert("RGB").crop((0, 150, 200, 330))), p.stem.replace("_", " frame ")) for p in iris]
        rows = [row(cells[i:i + 3]) for i in range(0, len(cells), 3)]
        col(rows).save(OUT / "iris_sheet.png")
    fl = sorted(RAW.glob("flight_*.png"))
    if fl:
        cells = [label(x3(Image.open(p).convert("RGB").crop((60, 240, 300, 330))), p.stem) for p in fl]
        col([row(cells[i:i + 3]) for i in range(0, len(cells), 3)]).save(OUT / "flight_glow.png")
    print("sheets written")


if __name__ == "__main__":
    main()
