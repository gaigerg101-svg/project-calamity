"""Lane L (Run 43): download PixelLab review candidates (url pattern with {i}) and lay them out as a numbered contact sheet at Nx.
usage: python tools/r43l/pl_sheet.py <url_with_{i}> <count> <out.png> [scale=4] [cols=8] [bg=hex]"""
import sys, io, urllib.request
from PIL import Image, ImageDraw
url, n, out = sys.argv[1], int(sys.argv[2]), sys.argv[3]
sc = int(sys.argv[4]) if len(sys.argv) > 4 else 4
cols = int(sys.argv[5]) if len(sys.argv) > 5 else 8
bg = sys.argv[6] if len(sys.argv) > 6 else "3a3550"
ims = []
for i in range(n):
    with urllib.request.urlopen(urllib.request.Request(url.replace("{i}", str(i)), headers={"User-Agent": "Mozilla/5.0"}), timeout=60) as r:
        ims.append(Image.open(io.BytesIO(r.read())).convert("RGBA"))
w, h = ims[0].size
rows = (n + cols - 1) // cols
cw, ch = w * sc + 4, h * sc + 14
sheet = Image.new("RGBA", (cols * cw, rows * ch), "#" + bg)
d = ImageDraw.Draw(sheet)
for i, im in enumerate(ims):
    x, y = (i % cols) * cw + 2, (i // cols) * ch + 12
    sheet.alpha_composite(im.resize((w * sc, h * sc), Image.NEAREST), (x, y))
    d.text((x, y - 11), str(i), fill="white")
sheet.convert("RGB").save(out)
print(out, sheet.size)
