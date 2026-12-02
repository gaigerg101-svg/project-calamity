"""Run 44 A (copy of tools/r43l/pl_fetch.py): download PixelLab animate_object clips into proofs/r44/a/gen/<name>/NN.png and write a labelled contact sheet at Nx.
usage: python tools/r43l/pl_fetch.py <name> [<name> ...] [--scale 3] [--bg 3a3550]   (names from tools/r44a/pl_clips.json)"""
import sys, io, os, json, urllib.request
from PIL import Image, ImageDraw
BASE = "https://backblaze.pixellab.ai/file/pixellab-characters/objects/1453e5c5-dbb2-4a2c-9271-9aa81be089d2/%s/animations/%s/unknown/%d.png"
ROOT = os.path.dirname(os.path.abspath(__file__))
clips = json.load(open(os.path.join(ROOT, "pl_clips.json")))
args = sys.argv[1:]
sc, bg = 3, "3a3550"
names = []
i = 0
while i < len(args):
    if args[i] == "--scale": sc = int(args[i + 1]); i += 2
    elif args[i] == "--bg": bg = args[i + 1]; i += 2
    else: names.append(args[i]); i += 1
out_root = os.path.join(ROOT, "..", "..", "proofs", "r44", "a", "gen")
for nm in names:
    oid, aid, n = clips[nm]
    d = os.path.join(out_root, nm)
    os.makedirs(d, exist_ok=True)
    ims = []
    for k in range(n):
        p = os.path.join(d, "%02d.png" % k)
        if not os.path.exists(p):
            with urllib.request.urlopen(urllib.request.Request(BASE % (oid, aid, k), headers={"User-Agent": "Mozilla/5.0"}), timeout=60) as r:
                open(p, "wb").write(r.read())
        ims.append(Image.open(p).convert("RGBA"))
    w, h = ims[0].size
    cols = 8
    rows = (n + cols - 1) // cols
    cw, ch = w * sc + 3, h * sc + 12
    sheet = Image.new("RGBA", (cols * cw, rows * ch), "#" + bg)
    dr = ImageDraw.Draw(sheet)
    for k, im in enumerate(ims):
        x, y = (k % cols) * cw + 1, (k // cols) * ch + 11
        sheet.alpha_composite(im.resize((w * sc, h * sc), Image.NEAREST), (x, y))
        dr.text((x, y - 10), str(k), fill="white")
    sp = os.path.join(out_root, nm + "_sheet.png")
    sheet.convert("RGB").save(sp)
    print(nm, n, (w, h), sp)
