"""Fetch a PixelLab job's frames to <dir>/NNNN.png and make a 3x contact sheet with the base drawing first (feet line marked).
python tools/r27/s_fetch.py <job_id> <n> <dir> [--base=<png>]"""
import os, sys, urllib.request
from PIL import Image, ImageDraw
job, n, d = sys.argv[1], int(sys.argv[2]), sys.argv[3]
base = next((a[7:] for a in sys.argv[4:] if a.startswith("--base=")), None)
os.makedirs(d, exist_ok=True)
ims = []
for i in range(n):
    p = os.path.join(d, "%04d.png" % i)
    req = urllib.request.Request("https://api.pixellab.ai/mcp/images/%s/download?index=%d" % (job, i), headers={"User-Agent": "calamity-r27s"})
    open(p, "wb").write(urllib.request.urlopen(req, timeout=60).read())
    ims.append(Image.open(p).convert("RGBA"))
if base:
    ims = [Image.open(base).convert("RGBA")] + ims
w, h = ims[0].size
s = 3
sheet = Image.new("RGBA", (len(ims) * (w * s + 4), h * s), (42, 34, 56, 255))
for i, im in enumerate(ims):
    a = im.split()[3].point(lambda v: 255 if v >= 128 else 0); im.putalpha(a)
    sheet.alpha_composite(im.resize((w * s, h * s), Image.NEAREST), (i * (w * s + 4), 0))
dr = ImageDraw.Draw(sheet)
dr.line([(0, 76 * s), (sheet.width, 76 * s)], fill=(255, 0, 255, 255))
sheet.save(os.path.join(d, "sheet.png"))
print(d, len(ims), "frames", (w, h))
