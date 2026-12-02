"""Run 62 R: the title shot and the end card from a Movie Maker take of the REAL title (tools/r62r/title_take.tscn, 640x360 PNG frames).
What the lead asked away is painted over with the title's own pixels, nothing else changes: the menu box (from the take's last frame
before the menu stood: the rain there holds still), the corner version word and the "DEMO 3  THE SHOWCASE" sub-line (the name plate's
own flat ink; F's R62 CONCISE row cuts that line in the game). The end card's two lines are drawn in the game's body font (m5x7, its
native 16 px, alpha 0 / 255, the UI's 1 px ink shadow) where the menu stood.
  python trailer/build/title_clean.py <frames dir> <first frame>  ->  captures/title_clean.mkv (title 150 f + card 233 f, lossless)"""
import subprocess
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
FONT = ROOT / "assets" / "ui" / "fonts" / "m5x7.ttf"
CREAM, DIM, INK = (0xF8, 0xF2, 0xE0), (0x9A, 0x93, 0xA8), (0x0B, 0x0A, 0x12)
LINES = [("Chapter 1 \u00b7 Play free", CREAM), ("[itch link]", DIM)]
N_TITLE, N_CARD = 150, 233
MENU = (244, 216, 397, 316)        # the menu box (x0, y0, x1, y1), its rim included
VERSION = (0, 341, 96, 360)        # "V0.1 SHOWCASE"
SUBLINE = (250, 155, 392, 168)     # "DEMO 3   THE SHOWCASE" inside the plate

src = Path(sys.argv[1])
first = int(sys.argv[2])
out_dir = ROOT / "captures" / "title_clean"
out_dir.mkdir(parents=True, exist_ok=True)
clean_ref = np.asarray(Image.open(src / ("f%08d.png" % first)).convert("RGB")).copy()  # before the menu stands
font = ImageFont.truetype(str(FONT), 16)
masks = []
for s, col in LINES:
    m = Image.new("L", (640, 40), 0)
    ImageDraw.Draw(m).text((0, 0), s, font=font, fill=255)
    m = m.point(lambda v: 255 if v >= 128 else 0)
    masks.append((m, col, m.getbbox()))
for k in range(N_TITLE + N_CARD):
    a = np.asarray(Image.open(src / ("f%08d.png" % (first + k))).convert("RGB")).copy()
    x0, y0, x1, y1 = MENU
    # the backdrop drifts one px every 10 ticks: the patch is taken where the backdrop now stands (the shift that best matches a band
    # beside the box, the rain aside)
    band = a[y0:y1, 120:x0].astype(int)
    best = min(range(-48, 49), key=lambda dy: np.abs(clean_ref[max(0, y0 - dy):max(0, y0 - dy) + (y1 - y0), 120:x0].astype(int) - band).mean()
               if 0 <= y0 - dy and y1 - dy <= 360 else 1e9)
    a[y0:y1, x0:x1] = clean_ref[y0 - best:y1 - best, x0:x1]
    x0, y0, x1, y1 = VERSION
    a[y0:y1, x0:x1] = a[y0 - 1:y0, x0:x1]  # the dark row above, carried down
    x0, y0, x1, y1 = SUBLINE
    a[y0:y1, x0:x1] = a[y0:y0 + 1, x0 - 4:x0 - 3]  # the plate's own flat ink, left of the line
    im = Image.fromarray(a.astype(np.uint8))
    if k >= N_TITLE:
        for i, (m, col, bb) in enumerate(masks):
            x = 320 - (bb[2] - bb[0]) // 2 - bb[0]
            y = 238 + i * 16
            im.paste(Image.new("RGB", m.size, INK), (x + 1, y + 1), m)
            im.paste(Image.new("RGB", m.size, col), (x, y), m)
    im.save(out_dir / ("c%04d.png" % k))
subprocess.run(["ffmpeg", "-v", "error", "-y", "-framerate", "60", "-i", str(out_dir / "c%04d.png"), "-c:v", "libx264rgb", "-preset", "veryfast",
                "-qp", "0", "-pix_fmt", "rgb24", str(ROOT / "captures" / "title_clean.mkv")], check=True)
Image.open(out_dir / "c0010.png").save(ROOT / "trailer" / "build" / "cards" / "title.png")
Image.open(out_dir / ("c%04d.png" % (N_TITLE + 100))).save(ROOT / "trailer" / "build" / "cards" / "end_card.png")
print("wrote captures/title_clean.mkv", N_TITLE + N_CARD, "frames")
