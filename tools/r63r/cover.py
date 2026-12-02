"""Run 63 R (L2): release/cover.png, 630 x 500 for itch. Built from the game's own kept art only (the credits picture
art/ui/r60_credits.png, the fonts in assets/approved/fonts): a 315 x 250 card composed at 1x, then scaled x2 with Nearest
(whole pixels, no smoothing, no generation). Text drawn at the fonts' native sizes with antialiasing off.
  python tools/r63r/cover.py
"""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
INK = (11, 9, 18)
CREAM = (238, 226, 200)
SOFT = (170, 160, 200)
TEAL = (95, 212, 232)


def text_mid(d: ImageDraw.ImageDraw, y: int, s: str, font: ImageFont.FreeTypeFont, col: tuple, w: int) -> None:
    box = d.textbbox((0, 0), s, font=font)
    d.text(((w - (box[2] - box[0])) // 2 - box[0], y), s, font=font, fill=col)


def main() -> None:
    W, H = 315, 250
    card = Image.new("RGB", (W, H), INK)
    pic = Image.open(ROOT / "art/ui/r60_credits.png").convert("RGBA")
    x0 = (pic.width - (W - 16)) // 2
    pic = pic.crop((x0, 0, x0 + W - 16, pic.height))
    card.paste(pic, (8, 8), pic)
    d = ImageDraw.Draw(card)
    d.fontmode = "1"
    big = ImageFont.truetype(str(ROOT / "assets/approved/fonts/alagard.ttf"), 16)
    small = ImageFont.truetype(str(ROOT / "assets/ui/fonts/m5x7.ttf"), 16)
    y = 8 + pic.height + 8
    text_mid(d, y, "PROJECT CALAMITY", big, CREAM, W)
    d.line([(W // 2 - 60, y + 20), (W // 2 + 60, y + 20)], fill=SOFT)
    text_mid(d, y + 24, "A GAME BY STUDIO HAVOC", small, TEAL, W)
    out = card.resize((W * 2, H * 2), Image.NEAREST)
    out.save(ROOT / "release/cover.png")
    print("COVER", out.size)


if __name__ == "__main__":
    main()
