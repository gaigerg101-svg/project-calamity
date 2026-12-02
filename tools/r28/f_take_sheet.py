"""Run 28 lane F: a 3x sheet of one PixelLab take (f0.png..fN.png in a folder) beside the source drawing, with the ground line.
    python tools/r28/f_take_sheet.py <take dir> [source png]  -> <take dir>/sheet_3x.png
Prints each frame's size, the colours count and the alpha values (0/255 only is required).
"""
import sys
from pathlib import Path

from PIL import Image, ImageDraw

d = Path(sys.argv[1])
src = Path(sys.argv[2]) if len(sys.argv) > 2 else Path(__file__).resolve().parents[2] / "assets/wip/r28f/unarmed/src/idle_pad.png"
frames = [src] + sorted(d.glob("f*.png"), key=lambda p: int(p.stem[1:]) if p.stem[1:].isdigit() else 0)
ims = [Image.open(f).convert("RGBA") for f in frames]
w, h = ims[0].size
S = 3
sheet = Image.new("RGB", (w * S * len(ims), h * S), (36, 32, 48))
for i, im in enumerate(ims):
    a = set(im.getchannel("A").getdata())
    cols = len(set(p[:3] for p in im.getdata() if p[3] > 0))
    print(frames[i].name, im.size, "alpha", sorted(a)[:4], "...", "colours", cols)
    bg = Image.new("RGBA", im.size, (36, 32, 48, 255))
    bg.alpha_composite(im)
    sheet.paste(bg.convert("RGB").resize((w * S, h * S), Image.NEAREST), (i * w * S, 0))
dr = ImageDraw.Draw(sheet)
dr.line([(0, 69 * S), (sheet.width, 69 * S)], fill=(90, 200, 90))
sheet.save(d / "sheet_3x.png")
