"""Run 35 lane U: the parry icon for the tree's row of earned powers, recoloured off gold (the lead, 19 Nov: the gold "+" read as the parry tell colour in a row of white icons).
Reads assets/ui/icons/tab/parry.png (ink outline, gold body ffc934, light fff08a) and writes assets/ui/icons/r35/parry.png with steel (b5b4d0) and cream (f8f2e0). The tab icon itself is untouched (the old Tab)."""
import os
from PIL import Image
src = Image.open("assets/ui/icons/tab/parry.png").convert("RGBA")
MAP = {(255, 201, 52): (181, 180, 208), (255, 240, 138): (248, 242, 224)}
out = Image.new("RGBA", src.size, (0, 0, 0, 0))
for y in range(src.height):
    for x in range(src.width):
        r, g, b, a = src.getpixel((x, y))
        if a:
            m = MAP.get((r, g, b), (r, g, b))
            out.putpixel((x, y), (m[0], m[1], m[2], 255))
os.makedirs("assets/ui/icons/r35", exist_ok=True)
out.save("assets/ui/icons/r35/parry.png")
print("ok")
