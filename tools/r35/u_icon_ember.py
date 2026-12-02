"""Run 35 lane U: the 12x12 flame icon for the sword's Ember path (assets/ui/icons/r35/ember.png), hand-drawn on the ichor / ferrum ramps. Alpha 0 or 255."""
import os
from PIL import Image
FLAME = [
    ".....r......",
    "....rr......",
    "....rro.....",
    "...rroo.r...",
    "...rooyr.r..",
    "..rooyyor...",
    "..rooyyyor..",
    ".rooyywyyor.",
    ".rooyywwyor.",
    ".rooyyywyor.",
    "..rooyyyor..",
    "...rrooorr..",
]
COL = {"o": "#bf5700", "y": "#e8823a", "w": "#ffc890", "r": "#8a4410"}  # the umbra (orange) ramp: gold stays parry only
img = Image.new("RGBA", (12, 12), (0, 0, 0, 0))
for y, row in enumerate(FLAME):
    for x, ch in enumerate(row):
        if ch in COL:
            h = COL[ch].lstrip("#")
            img.putpixel((x, y), (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), 255))
out = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "ui", "icons", "r35")
os.makedirs(out, exist_ok=True)
img.save(os.path.join(out, "ember.png"))
print("ok")
