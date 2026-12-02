#!/usr/bin/env python3
"""Run 18 lane B (GG: "the eye isn't centred, maybe off by a pixel"): where a hero drawing has its own drawn eye glint (the near-white
pixel the PixelLab body paints in the eye, 244/238/224 or brighter) within 3 px of the eye socket, the socket moves ONTO that pixel, so the
lit eye's centre is the drawing's eye (Run 16 put the socket one pixel toward the crown of the face patch: 1-3 px off the glint).
Run after tools/r16d/eye_sockets.py.   python -I tools/r18b/eye_on_glint.py"""
import glob
import json
import os
from PIL import Image
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
moved = checked = 0
for f in glob.glob(os.path.join(ROOT, "data/anim/hero_pl/sockets/*_sockets.json")):
    sk = json.load(open(f))
    changed = False
    for name, st in sk["strips"].items():
        png = os.path.join(ROOT, "assets/approved/hero_pl", f"{name}.png")
        if not os.path.exists(png):
            continue
        im = Image.open(png).convert("RGBA")
        px = im.load()
        cw = (st.get("cell") or sk.get("cell_size") or [64, 64])[0]
        for d in st["drawings"]:
            if "eye" not in d:
                continue
            checked += 1
            ex, ey = d["eye"]
            x0 = d["i"] * cw
            best = None
            for dy in range(-3, 4):
                for dx in range(-3, 4):
                    x, y = x0 + ex + dx, ey + dy
                    if x0 <= x < x0 + cw and 0 <= y < im.height:
                        c = px[x, y]
                        if c[3] and min(c[:3]) >= 170 and c[0] >= c[1] >= c[2]:  # a warm near-white: the drawn eye light (bone 217/203/176 or white), never the steel trim
                            k = abs(dx) + abs(dy)
                            if best is None or k < best[0]:
                                best = (k, dx, dy)
            if best and best[0] > 0:
                d["eye"] = [ex + best[1], ey + best[2]]
                moved += 1
                changed = True
    if changed:
        open(f, "w", newline="\n").write(json.dumps(sk, indent=1) + "\n")
print("eye sockets checked", checked, "moved onto the drawn glint", moved)
