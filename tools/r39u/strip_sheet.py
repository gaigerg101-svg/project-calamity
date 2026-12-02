"""Run 39 U: 3x contact sheets of the PACKED strips (what the book plays): proofs/r39/u/clips_sheets/<id>_3x.png.   python tools/r39u/strip_sheet.py id[,id]"""
import sys, json, os
from PIL import Image, ImageDraw
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
j = json.load(open(os.path.join(ROOT, "data", "tree_clips_r38.json")))
os.makedirs(os.path.join(ROOT, "proofs", "r39", "u", "clips_sheets"), exist_ok=True)
for cid in sys.argv[1].split(","):
    im = Image.open(os.path.join(ROOT, "assets", "ui", "r38", "clips", cid + ".png")).convert("RGB")
    w, h, n = j[cid]["w"], j[cid]["h"], j[cid]["frames"]
    cols, S = 6, 3
    rows = (n + cols - 1) // cols
    sh = Image.new("RGB", (cols * (w * S + 4), rows * (h * S + 4)), (12, 12, 16))
    d = ImageDraw.Draw(sh)
    for i in range(n):
        f = im.crop((i * w, 0, (i + 1) * w, h)).resize((w * S, h * S), Image.NEAREST)
        x, y = (i % cols) * (w * S + 4), (i // cols) * (h * S + 4)
        sh.paste(f, (x, y))
        d.text((x + 3, y + 2), str(i), fill=(255, 255, 255))
    out = os.path.join(ROOT, "proofs", "r39", "u", "clips_sheets", cid + "_3x.png")
    sh.save(out)
    print(out, sh.size)
