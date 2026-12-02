"""Run 43 E: download every candidate of a PixelLab image job -> a numbered 3x contact sheet (each candidate cropped to its content box).
usage: python tools/r43e/pl_cands.py <job_id> <name> [n=25] [scale=3] [cols=9]"""
import sys, os, urllib.request
from PIL import Image, ImageDraw
job, name = sys.argv[1], sys.argv[2]
n = int(sys.argv[3]) if len(sys.argv) > 3 else 25
sc = int(sys.argv[4]) if len(sys.argv) > 4 else 3
cols = int(sys.argv[5]) if len(sys.argv) > 5 else 9
root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "proofs", "r43", "e", "cands", name)
os.makedirs(root, exist_ok=True)
ims = []
for i in range(n):
    p = os.path.join(root, "c%02d.png" % i)
    if not os.path.exists(p):
        try:
            with urllib.request.urlopen("https://api.pixellab.ai/mcp/images/%s/download?index=%d" % (job, i), timeout=60) as r:
                open(p, "wb").write(r.read())
        except Exception as e:
            print("stop at", i, e); break
    ims.append(Image.open(p).convert("RGBA"))
n = len(ims)
w, h = ims[0].size
rows = (n + cols - 1) // cols
sheet = Image.new("RGBA", (cols * (w * sc + 6), rows * (h * sc + 14)), (28, 36, 64, 255))
d = ImageDraw.Draw(sheet)
for i, im in enumerate(ims):
    x, y = (i % cols) * (w * sc + 6) + 3, (i // cols) * (h * sc + 14) + 12
    sheet.alpha_composite(im.resize((w * sc, h * sc), Image.NEAREST), (x, y))
    d.text((x, y - 11), str(i), fill=(255, 255, 255, 255))
out = os.path.join(root, "sheet.png")
sheet.save(out)
print(out, sheet.size, ims[0].size, n)
