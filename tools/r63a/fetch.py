"""Run 63 A: fetch a PixelLab job's candidates (no-auth download URLs) into a folder and make a contact sheet at a chosen scale.

python tools/r63a/fetch.py <job_id> <n> <out dir> [scale=4] [cols=12] [bg=hex]
  -> <out dir>/c00.png .. c<n-1>.png and <out dir>/sheet.png (each candidate on a dark plate, its index under it)
"""
from __future__ import annotations

import io
import sys
import urllib.request
from pathlib import Path

from PIL import Image, ImageDraw

URL = "https://api.pixellab.ai/mcp/images/{job}/download?index={i}"


def main() -> None:
    job, n, out = sys.argv[1], int(sys.argv[2]), Path(sys.argv[3])
    scale = int(sys.argv[4]) if len(sys.argv) > 4 else 4
    cols = int(sys.argv[5]) if len(sys.argv) > 5 else 12
    bg = tuple(int(sys.argv[6][k:k + 2], 16) for k in (0, 2, 4)) if len(sys.argv) > 6 else (46, 39, 66)
    out.mkdir(parents=True, exist_ok=True)
    ims = []
    for i in range(n):
        p = out / f"c{i:02d}.png"
        if not p.exists():
            with urllib.request.urlopen(URL.format(job=job, i=i), timeout=60) as r:
                data = r.read()
            Image.open(io.BytesIO(data)).save(p)
        ims.append(Image.open(p).convert("RGBA"))
    w, h = ims[0].size
    cw, ch = w * scale + 8, h * scale + 18
    rows = (n + cols - 1) // cols
    sheet = Image.new("RGB", (cols * cw, rows * ch), (11, 9, 18))
    d = ImageDraw.Draw(sheet)
    for i, im in enumerate(ims):
        x, y = (i % cols) * cw, (i // cols) * ch
        plate = Image.new("RGBA", im.size, bg + (255,))
        plate.alpha_composite(im)
        sheet.paste(plate.convert("RGB").resize((w * scale, h * scale), Image.NEAREST), (x + 4, y + 2))
        d.text((x + 4, y + h * scale + 4), str(i), fill=(248, 242, 224))
    sheet.save(out / "sheet.png")
    print("wrote", out / "sheet.png", sheet.size)


if __name__ == "__main__":
    main()
