"""Run 35 lane U: the 16x16 icon of the second dash charge (Kit key "dash2", lane M's earned charge) for the tree's row of earned powers: two small triangles, one steel and one cream,
ink outline, hand-drawn on the palette (art/palette.json). Alpha 0 or 255. python tools/r35/u_icon_dash2.py -> assets/ui/icons/r35/dash2.png"""
from PIL import Image
INK = (11, 9, 18, 255)
STEEL = (181, 180, 208, 255)
CREAM = (248, 242, 224, 255)
TRI = ["oo...", "o#o..", "o##o.", "o###o", "o##o.", "o#o..", "oo..."]
im = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
for ox, fill in ((1, STEEL), (8, CREAM)):
    for j, row in enumerate(TRI):
        for i, ch in enumerate(row):
            if ch == "o":
                im.putpixel((ox + i, 4 + j), INK)
            elif ch == "#":
                im.putpixel((ox + i, 4 + j), fill)
im.save("assets/ui/icons/r35/dash2.png")
print("ok")
