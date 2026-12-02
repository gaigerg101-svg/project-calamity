"""Run 35 lane U: the HUD / tree bow picture (assets/ui/icons/r35/bow.png), 16x16, bold: the old bow icon was a thin dim teal outline whose arrow head and string made a "play button" at 1x (the lead, 19 Nov).
A 2 px limb arc in the sagitta ramp (light edge, body, shade), a brown grip, a cream string, an ink outline; no arrow. Alpha 0 or 255. python tools/r35/u_icon_bow.py"""
import math
import os
from PIL import Image

S1, S2, S3, S4 = (12, 63, 76), (20, 128, 138), (46, 208, 190), (154, 245, 220)
INK, CREAM, TAN, LEATHER = (11, 9, 18), (248, 242, 224), (156, 106, 66), (107, 66, 48)
W = 16
px = {}  # (x, y) -> colour
cx, cy, R = 12.0, 7.5, 6.9
for y in range(W):
    for x in range(W):
        d = math.hypot(x + 0.5 - cx, y + 0.5 - cy)
        ang = math.degrees(math.atan2(-(y + 0.5 - cy), x + 0.5 - cx)) % 360.0
        if 98.0 <= ang <= 262.0:
            half = 0.75 + 0.85 * math.cos(math.radians(ang - 180.0) * 90.0 / 82.0)  # a limb that thickens into the belly and thins to the tips
            if abs(d - R) <= half:
                t = (d - (R - half)) / (2.0 * half)  # 0 inner edge .. 1 outer edge
                px[(x, y)] = S4 if t > 0.66 else (S3 if t > 0.28 else S2)
# the string: a straight cream line between the limb tips
tips = sorted([(x, y) for (x, y) in px if x >= 7], key=lambda p: p[1])
top, bot = tips[0], tips[-1]
sx = max(top[0], bot[0]) - 1
for y in range(top[1], bot[1] + 1):
    px[(sx, y)] = CREAM
# the grip: tan with a dark lower half where the hand is
mid = [(x, y) for (x, y) in px if 6 <= y <= 9 and px[(x, y)] in (S2, S3, S4) and x <= 6]
for (x, y) in mid:
    px[(x, y)] = TAN if y in (6, 7) else LEATHER
# the arrow: a cream shaft from the string to the right, a bright head, fletching at the tail (drawn before the flip: it points LEFT here, RIGHT after)
for x in range(sx - 5, sx):
    px[(x, 7)] = CREAM
    px[(x, 8)] = CREAM if x > sx - 4 else (181, 180, 208)
for (x, y) in [(sx - 6, 7), (sx - 6, 8), (sx - 5, 6), (sx - 5, 9), (sx - 7, 7), (sx - 7, 8), (sx - 4, 5), (sx - 4, 10)]:
    px[(x, y)] = S4 if (x, y) in [(sx - 6, 7), (sx - 6, 8), (sx - 7, 7), (sx - 7, 8)] else S3
for (x, y) in [(sx + 1, 6), (sx + 2, 5), (sx + 1, 9), (sx + 2, 10), (sx + 2, 7), (sx + 2, 8), (sx + 1, 7), (sx + 1, 8)]:
    px[(x, y)] = (181, 180, 208)  # the fletching
img = Image.new("RGBA", (W, W), (0, 0, 0, 0))
for (x, y), c in px.items():
    img.putpixel((x, y), c + (255,))
for (x, y) in list(px):  # the ink outline: every empty 4-neighbour of a drawn pixel
    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        nx, ny = x + dx, y + dy
        if 0 <= nx < W and 0 <= ny < W and img.getpixel((nx, ny))[3] == 0:
            img.putpixel((nx, ny), INK + (255,))
img = img.transpose(Image.FLIP_LEFT_RIGHT)  # the belly toward the target (right), the string on the archer's side
out = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "ui", "icons", "r35")
os.makedirs(out, exist_ok=True)
img.save(os.path.join(out, "bow.png"))
print("ok")
