"""Run 27 lane S: pad a drawing onto the animation canvas (W x H), feet on y=H-FOOT, its body centre at x=CX. Prints the base64 too (--b64).
python tools/r27/s_pad.py in.png out.png [--w=96] [--h=80] [--cx=40] [--foot=4] [--b64]"""
import sys, base64
from PIL import Image
a = dict(x[2:].split("=") for x in sys.argv[3:] if "=" in x)
W, H, CX, FOOT = int(a.get("w", 96)), int(a.get("h", 80)), int(a.get("cx", 40)), int(a.get("foot", 4))
im = Image.open(sys.argv[1]).convert("RGBA")
al = im.split()[3].point(lambda v: 255 if v >= 128 else 0); im.putalpha(al)
bb = im.getbbox(); im = im.crop(bb)
# the body centre: the median x of the lower half's opaque columns (the sword skews the bbox)
px = im.load(); xs = [x for y in range(im.height // 2, im.height) for x in range(im.width) if px[x, y][3] > 0]
xs.sort(); bx = xs[len(xs) // 2]
out = Image.new("RGBA", (W, H), (0, 0, 0, 0))
out.alpha_composite(im, (CX - bx, H - FOOT - im.height))
out.save(sys.argv[2])
print(sys.argv[2], "body x in cell", CX, "feet y", H - FOOT, "size", im.size)
if "--b64" in sys.argv:
    print(base64.b64encode(open(sys.argv[2], "rb").read()).decode())
