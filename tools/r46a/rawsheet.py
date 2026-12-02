"""1x raw sheet of one or more takes (cropped to the body's box), for a quick look. python tools/r46a/rawsheet.py out.png take1 take2 ..."""
import sys
from pathlib import Path
from PIL import Image, ImageDraw
ROOT = Path(__file__).resolve().parents[2]
T = ROOT / "assets/bosses/rimefang_r46/src/takes"
out = sys.argv[1]
rows = []
for t in sys.argv[2:]:
    fs = sorted((T / t).glob("f*.png"), key=lambda p: int(p.stem[1:]))
    ims = [Image.open(f).convert("RGBA") for f in fs]
    box = None
    for im in ims:
        b = im.getbbox()
        if b:
            box = b if box is None else (min(box[0], b[0]), min(box[1], b[1]), max(box[2], b[2]), max(box[3], b[3]))
    rows.append((t, [im.crop(box) for im in ims]))
cols = 12
W = max(r[1][0].width for r in rows); H = max(r[1][0].height for r in rows)
nrow = sum((len(r[1]) + cols - 1) // cols for r in rows)
sh = Image.new("RGBA", (cols * W, nrow * (H + 10)), (38, 46, 74, 255)); d = ImageDraw.Draw(sh)
y = 0
for t, ims in rows:
    for i, im in enumerate(ims):
        if i and i % cols == 0:
            y += H + 10
        sh.alpha_composite(im, ((i % cols) * W, y + 10)); d.text(((i % cols) * W + 2, y), f"{t} {i}", fill=(255, 255, 255, 255))
    y += H + 10
sh.convert("RGB").save(out); print(sh.size)
