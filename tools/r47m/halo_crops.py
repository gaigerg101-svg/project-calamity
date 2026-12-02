"""Run 47 lane M: 5x crops of the halo region (halo socket +-22 x +-12) of up to 2 new drawings of every segment, one contact sheet per phase, to read DOTTED arcs by eye.
  python tools/r47m/halo_crops.py [fall|cloister]  -> proofs/r47/m/halo_crops_<phase>.png"""
import json, sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw
ROOT = Path(__file__).resolve().parents[2]
ph = sys.argv[1] if len(sys.argv) > 1 else "fall"
src = ROOT / "assets/bosses/desire_r47/src" / ph
SC = 5
W, H = 44, 24
tiles = []
for sd in sorted(p for p in src.iterdir() if (p / "seg.json").exists()):
    m = json.loads((sd / "seg.json").read_text())
    if m["n"] == 0:
        continue
    fr = np.array(Image.open(sd / "frames.png").convert("RGBA"))
    ks = sorted({0, m["n"] // 2, m["n"] - 1})[:3]
    for k in ks:
        hx, hy = m["sockets"][k]["halo"]
        x0, y0 = max(0, hx - W // 2), max(0, hy - H // 2 - 4)
        c = fr[y0:y0 + H, k * 160 + x0:k * 160 + x0 + W]
        im = Image.fromarray(c).resize((W * SC, H * SC), Image.NEAREST)
        bg = Image.new("RGBA", im.size, (38, 46, 74, 255))
        bg.alpha_composite(im)
        d = ImageDraw.Draw(bg)
        d.text((2, 1), f"{sd.name} #{k}", fill=(255, 255, 255, 255))
        tiles.append(bg)
cols = 8
rows = (len(tiles) + cols - 1) // cols
sh = Image.new("RGBA", (cols * W * SC, rows * H * SC), (20, 20, 30, 255))
for i, t in enumerate(tiles):
    sh.alpha_composite(t, ((i % cols) * W * SC, (i // cols) * H * SC))
out = ROOT / f"proofs/r47/m/halo_crops_{ph}.png"
sh.convert("RGB").save(out)
print(out, len(tiles), "tiles", sh.size)
