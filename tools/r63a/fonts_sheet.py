"""Run 63 A (L3): the header-font sheet from tools/r63a/fonts_shots.gd's stills (proofs/r63/a/fonts_raw).

python tools/r63a/fonts_sheet.py  ->  proofs/r63/a/fonts.png (1x: the four title screens as the game draws them, 2 x 2, labelled under each)
                                      proofs/r63/a/fonts_3x.png (the title's header and the map panel's header, cropped, at 3x, one row per option)
Labels are drawn in a plain 1-bit font OUTSIDE the stills; the stills themselves are untouched.
"""
from __future__ import annotations

from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
RAW = ROOT / "proofs/r63/a/fonts_raw"
OUT = ROOT / "proofs/r63/a"
OPTS = [("a_now_blackletter", "A  TODAY: Not Jam Blackletter 16"), ("b_alagard_caps", "B  alagard 16, capitals (the big area titles' face)"),
        ("c_alkhemikal", "C  Alkhemikal 16"), ("d_m6x11_caps", "D  m6x11 16, capitals")]
LABEL_FONT = ImageFont.truetype(str(ROOT / "assets/approved/fonts/m6x11.ttf"), 16)
BG = (11, 9, 18)
FG = (248, 242, 224)


def label(img: Image.Image, xy: tuple[int, int], s: str) -> None:
    d = ImageDraw.Draw(img)
    d.fontmode = "1"
    d.text(xy, s, font=LABEL_FONT, fill=FG)


def main() -> None:
    W, H, L = 640, 360, 20
    sheet = Image.new("RGB", (W * 2 + 8, (H + L) * 2 + 8), BG)
    for i, (tag, name) in enumerate(OPTS):
        im = Image.open(RAW / f"title_{tag}.png").convert("RGB")
        x = (i % 2) * (W + 8)
        y = (i // 2) * (H + L + 8)
        sheet.paste(im, (x, y))
        label(sheet, (x + 4, y + H + 3), name)
    sheet.save(OUT / "fonts.png")
    # 3x crops: the title's plate (x 190-450, y 100-172) and the map panel's header (x 0-230, y 296-360)
    tbox = (190, 100, 450, 172)
    mbox = (0, 296, 232, 352)
    tw, th = (tbox[2] - tbox[0]) * 3, (tbox[3] - tbox[1]) * 3
    mw, mh = (mbox[2] - mbox[0]) * 3, (mbox[3] - mbox[1]) * 3
    rowh = max(th, mh) + L
    big = Image.new("RGB", (tw + mw + 24, rowh * len(OPTS) + 8), BG)
    for i, (tag, name) in enumerate(OPTS):
        t = Image.open(RAW / f"title_{tag}.png").convert("RGB").crop(tbox)
        m = Image.open(RAW / f"map_{tag}.png").convert("RGB").crop(mbox)
        y = i * rowh
        big.paste(t.resize((tw, th), Image.NEAREST), (0, y))
        big.paste(m.resize((mw, mh), Image.NEAREST), (tw + 12, y))
        label(big, (4, y + max(th, mh) + 2), name + "   (title plate | map panel, 3x)")
    big.save(OUT / "fonts_3x.png")
    print("wrote", OUT / "fonts.png", OUT / "fonts_3x.png")


if __name__ == "__main__":
    main()
