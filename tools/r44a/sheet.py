"""Run 44 A: a 3x (or --scale N) contact sheet of baked strips: python tools/r44a/sheet.py <out.png> <kind> [<kind> ...] [--scale 3] [--bg 2a2f4a]
One row per kind (assets/fx/r44/<kind>/<kind>.png, else assets/fx/r43/...), every frame of the strip, frame numbers above."""
import json, os, sys
from PIL import Image, ImageDraw
ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
args = sys.argv[2:]
sc, bg, kinds = 3, "2a2f4a", []
i = 0
while i < len(args):
    if args[i] == "--scale": sc = int(args[i + 1]); i += 2
    elif args[i] == "--bg": bg = args[i + 1]; i += 2
    else: kinds.append(args[i]); i += 1
rows = []
for k in kinds:
    for r in ("r44", "r43"):
        p = os.path.join(ROOT, "assets", "fx", r, k, k + ".png")
        if os.path.exists(p):
            m = json.load(open(p[:-4] + ".json"))
            rows.append((k, Image.open(p).convert("RGBA"), m))
            break
W = max(m["frames"] * (m["w"] * sc + 3) for _, _, m in rows) + 4
H = sum(m["h"] * sc + 14 for _, _, m in rows) + 4
sh = Image.new("RGBA", (W, H), "#" + bg)
dr = ImageDraw.Draw(sh)
y = 2
for k, im, m in rows:
    dr.text((2, y), k, fill="white")
    y += 12
    for f in range(m["frames"]):
        fr = im.crop((f * m["w"], 0, (f + 1) * m["w"], m["h"])).resize((m["w"] * sc, m["h"] * sc), Image.NEAREST)
        sh.alpha_composite(fr, (2 + f * (m["w"] * sc + 3), y))
    y += m["h"] * sc + 2
sh.convert("RGB").save(sys.argv[1])
print(sys.argv[1], sh.size)
