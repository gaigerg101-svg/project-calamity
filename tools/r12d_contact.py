"""Run 12 lane D: a contact sheet of an fx sheet (frames from its JSON) on a dark game-like background, at 3x nearest.
  python tools/r12d_contact.py <sheet.png> <out.png> [cols]"""
import json, sys
from PIL import Image
src, out = sys.argv[1], sys.argv[2]
cols = int(sys.argv[3]) if len(sys.argv) > 3 else 6
im = Image.open(src).convert("RGBA")
meta = json.load(open(src[:-4] + ".json"))
frames = [f["frame"] for f in meta["frames"]]
w, h = frames[0]["w"], frames[0]["h"]
rows = (len(frames) + cols - 1) // cols
sheet = Image.new("RGBA", (cols * (w + 2), rows * (h + 2)), (26, 21, 38, 255))
for i, f in enumerate(frames):
    c = im.crop((f["x"], f["y"], f["x"] + f["w"], f["y"] + f["h"]))
    sheet.alpha_composite(c, ((i % cols) * (w + 2), (i // cols) * (h + 2)))
sheet.resize((sheet.width * 3, sheet.height * 3), Image.NEAREST).save(out)
print(out, len(frames), "frames", w, "x", h)
