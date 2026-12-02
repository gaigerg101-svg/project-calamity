#!/usr/bin/env python3
"""Run 37 lane E: PixelLab helper. dl <job_id> <prefix> [n]: download a job's candidates into proofs/r37/e/art/<prefix>_<i>.png.
sheet <out.png> <scale> <file>...: a labelled contact sheet at <scale>x on a dusk-blue field (nearest)."""
import os, sys, urllib.request
from PIL import Image, ImageDraw
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
ART = os.path.join(ROOT, "proofs", "r37", "e", "art")

def dl(job, prefix, n=4):
    os.makedirs(ART, exist_ok=True)
    for i in range(n):
        u = f"https://api.pixellab.ai/mcp/images/{job}/download?index={i}"
        try:
            data = urllib.request.urlopen(u, timeout=40).read()
        except Exception as e:
            print("fail", i, e); continue
        open(os.path.join(ART, f"{prefix}_{i}.png"), "wb").write(data)
        print("ok", f"{prefix}_{i}.png", len(data))

def sheet(out, scale, files, cols=4):
    ims = [Image.open(f).convert("RGBA") for f in files]
    w = max(i.width for i in ims) * scale; h = max(i.height for i in ims) * scale
    rows = (len(ims) + cols - 1) // cols
    S = Image.new("RGBA", (cols * (w + 8) + 8, rows * (h + 22) + 8), (28, 36, 64, 255))
    d = ImageDraw.Draw(S)
    for k, (im, f) in enumerate(zip(ims, files)):
        x = 8 + (k % cols) * (w + 8); y = 8 + (k // cols) * (h + 22)
        S.alpha_composite(im.resize((im.width * scale, im.height * scale), Image.NEAREST), (x, y + 14))
        d.text((x, y), os.path.basename(f), fill=(255, 255, 255, 255))
    S.save(out); print("wrote", out, S.size)

if __name__ == "__main__":
    if sys.argv[1] == "dl":
        dl(sys.argv[2], sys.argv[3], int(sys.argv[4]) if len(sys.argv) > 4 else 4)
    elif sys.argv[1] == "sheet":
        sheet(sys.argv[2], int(sys.argv[3]), sys.argv[4:])
