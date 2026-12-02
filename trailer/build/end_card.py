"""Run 62 R: the end card, drawn at the game's native 640x360 on a frame of the REAL title screen (a Movie Maker frame of
rooms/showcase/title.tscn), in the game's own body font (m5x7, CC0) at its native 16 px with no anti-aliasing (alpha 0 or 255) and the
UI's 1 px ink shadow; cut.py scales it x3 nearest like every shot.
  python trailer/build/end_card.py <title frame png>  ->  trailer/build/cards/title.png, trailer/build/cards/end_card.png"""
import sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
FONT = ROOT / "assets" / "ui" / "fonts" / "m5x7.ttf"
CREAM = (0xF8, 0xF2, 0xE0)
DIM = (0x9A, 0x93, 0xA8)
INK = (0x0B, 0x0A, 0x12)
LINES = [("Chapter 1 · Play free", CREAM), ("[itch link]", DIM)]

src = Image.open(sys.argv[1]).convert("RGB")
assert src.size == (640, 360), src.size
out = ROOT / "trailer" / "build" / "cards"
out.mkdir(parents=True, exist_ok=True)
src.save(out / "title.png")
card = src.copy()
px = card.load()
# the title's menu panel (its gold rim) is covered by a plain ink panel of the same box; the logo plate above stays as the game draws it
gold = [(x, y) for y in range(180, 360) for x in range(640) if px[x, y][0] > 150 and 90 < px[x, y][1] < 190 and px[x, y][2] < 110]
x0, x1 = min(p[0] for p in gold), max(p[0] for p in gold)
y0, y1 = min(p[1] for p in gold), max(p[1] for p in gold)
print("menu panel", x0, y0, x1, y1)
d = ImageDraw.Draw(card)
d.rectangle([x0, y0, x1, y1], fill=INK)
font = ImageFont.truetype(str(FONT), 16)
cy = (y0 + y1) // 2 - 12
for i, (s, col) in enumerate(LINES):
    m = Image.new("L", (640, 40), 0)
    ImageDraw.Draw(m).text((0, 0), s, font=font, fill=255)
    m = m.point(lambda v: 255 if v >= 128 else 0)
    bb = m.getbbox()
    w = bb[2] - bb[0]
    x = 320 - w // 2 - bb[0]
    y = cy + i * 14
    card.paste(Image.new("RGB", m.size, INK), (x + 1, y + 1), m)
    card.paste(Image.new("RGB", m.size, col), (x, y), m)
card.save(out / "end_card.png")
print("wrote", out / "end_card.png")
