"""Run 35 lane U: a 16x16 staff icon for the HUD's weapon slot and the tree's magic root (the old hand-and-orb read as bare hands to a stranger).
Hand-drawn on the game's palette (art/palette.json): ink outline, leather shaft, arcanum orb with a white core. Alpha is 0 or 255.
python tools/r35/u_icon_staff.py  ->  assets/ui/icons/r35/staff.png
"""
import math
import os
from PIL import Image

PAL = {"k": "#0b0912", "b": "#6b4230", "B": "#9c6a42", "p": "#5b47c9", "v": "#8f80f0", "V": "#d0c8ff", "w": "#f8f2e0", "d": "#2e2273"}


def hexrgb(h):
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), 255)


ROWS = [
    "................",
    "......V.........",
    ".....kkkk..V....",
    "....kdvvpk......",
    "...kdvVwvpk.....",
    "..VkpvVvvpk.....",
    "...kppvvpdk.....",
    "....kkppdkBk....",
    "......kkkBbk....",
    ".....kBBbk......",
    "....kBbk........",
    "...kBbk.........",
    "..kBbk..........",
    ".kBbk...........",
    ".kbk............",
    "..k.............",
]
img = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
for y, row in enumerate(ROWS):
    for x, ch in enumerate(row):
        if ch in PAL:
            img.putpixel((x, y), hexrgb(PAL[ch]))
out = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "ui", "icons", "r35")
os.makedirs(out, exist_ok=True)
img.save(os.path.join(out, "staff.png"))
big = img.resize((16 * 12, 16 * 12), Image.NEAREST)
big.save("C:/Users/gaige/AppData/Local/Temp/claude/521cbeb8334c65a5/ca6958e8-98ec-447e-a64a-442f9b1ee373/scratchpad/staff_x12.png")
print("ok")
