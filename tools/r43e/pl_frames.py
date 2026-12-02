"""Run 43 E: download every frame of a PixelLab animation job -> proofs/r43/e/takes/<name>/f00.png.. and a 3x strip (cropped to the union bbox).
usage: python tools/r43e/pl_frames.py <job_id> <name> [n] [scale=3] [cols=8]"""
import sys, os, urllib.request, urllib.error
import numpy as np
from PIL import Image, ImageDraw
job, name = sys.argv[1], sys.argv[2]
n = int(sys.argv[3]) if len(sys.argv) > 3 else 8
sc = int(sys.argv[4]) if len(sys.argv) > 4 else 3
cols = int(sys.argv[5]) if len(sys.argv) > 5 else 8
root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "proofs", "r43", "e", "takes", name)
os.makedirs(root, exist_ok=True)
ims = []
for i in range(n):
    p = os.path.join(root, "f%02d.png" % i)
    if not os.path.exists(p):
        try:
            with urllib.request.urlopen("https://api.pixellab.ai/mcp/images/%s/download?index=%d" % (job, i), timeout=60) as r:
                open(p, "wb").write(r.read())
        except urllib.error.HTTPError as e:
            print("not ready / missing", i, e.code); break
    ims.append(Image.open(p).convert("RGBA"))
if not ims:
    sys.exit(1)
n = len(ims)
a = np.stack([np.array(im)[..., 3] > 0 for im in ims])
ys, xs = np.nonzero(a.any(0))
x0, x1, y0, y1 = max(0, xs.min() - 3), min(ims[0].width, xs.max() + 4), max(0, ys.min() - 3), min(ims[0].height, ys.max() + 4)
cw, ch = x1 - x0, y1 - y0
rows = (n + cols - 1) // cols
sheet = Image.new("RGBA", (min(n, cols) * (cw * sc + 4) + 4, rows * (ch * sc + 14) + 4), (28, 36, 64, 255))
d = ImageDraw.Draw(sheet)
for i, im in enumerate(ims):
    ox, oy = 4 + (i % cols) * (cw * sc + 4), 4 + (i // cols) * (ch * sc + 14) + 10
    sheet.alpha_composite(im.crop((x0, y0, x1, y1)).resize((cw * sc, ch * sc), Image.NEAREST), (ox, oy))
    d.text((ox + 2, oy - 10), str(i), fill=(255, 255, 255, 255))
out = os.path.join(root, "strip.png")
sheet.save(out)
print(out, sheet.size, "frame", ims[0].size, "bbox", (x0, y0, x1, y1), "n", n)
