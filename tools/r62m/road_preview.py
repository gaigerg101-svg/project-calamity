"""Run 62 M (r62next_m): preview the lit road's waypoints (data/map/route.json "road" per area) over D's picture, no Godot.
python tools/r62m/road_preview.py <out.png>   (3x, the walked road bone-white up to the Wasteland, the rest dusk)"""
import json, math, os, sys
from PIL import Image, ImageDraw
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
d = json.load(open(os.path.join(ROOT, "data/map/route.json")))
im = Image.open(os.path.join(ROOT, "art/ui/r62/map/map_bg.png")).convert("RGB")
dr = ImageDraw.Draw(im)
areas = d["areas"]
here = 4
for i in range(1, len(areas)):
    pts = [tuple(areas[i - 1]["at"])] + [tuple(p) for p in areas[i].get("road", [])] + [tuple(areas[i]["at"])]
    for end in (0, -1):
        a, b = pts[end], pts[1 if end == 0 else -2]
        L = math.hypot(b[0] - a[0], b[1] - a[1]) or 1.0
        pts[end] = (a[0] + (b[0] - a[0]) / L * 22, a[1] + (b[1] - a[1]) / L * 22)
    col = (248, 242, 224) if i <= here else (46, 39, 66)
    for k in range(len(pts) - 1):
        dr.line((pts[k][0], pts[k][1] + 2, pts[k + 1][0], pts[k + 1][1] + 2), fill=(11, 9, 18), width=2)
        dr.line((pts[k], pts[k + 1]), fill=col, width=2)
for a in areas:
    x, y = a["at"]
    em = os.path.join(ROOT, a["emblem"].replace("res://", ""))
    if os.path.exists(em):
        e = Image.open(em).convert("RGBA")
        im.paste(e, (x - 20, y - 20), e)
im.resize((im.width * 3, im.height * 3), Image.NEAREST).save(sys.argv[1])
print("ok", sys.argv[1])
