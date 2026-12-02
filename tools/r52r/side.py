"""Run 52 R: in-game captures side by side, row OFF above row ON, per tick: python tools/r52r/side.py <off dir> <on dir> <out.png> <crop x,y,w,h> <first> <last> [step cols scale]"""
from __future__ import annotations

import glob
import sys

from PIL import Image, ImageDraw


def frames(d: str) -> dict[int, str]:
    out = {}
    for f in glob.glob(d + "/*.png"):
        n = f.replace("\\", "/").split("/")[-1].split("_")[1]
        out[int(n[1:])] = f
    return out


def main() -> None:
    off, on, out = sys.argv[1], sys.argv[2], sys.argv[3]
    x, y, w, h = [int(v) for v in sys.argv[4].split(",")]
    first, last = int(sys.argv[5]), int(sys.argv[6])
    step = int(sys.argv[7]) if len(sys.argv) > 7 else 1
    cols = int(sys.argv[8]) if len(sys.argv) > 8 else 6
    sc = int(sys.argv[9]) if len(sys.argv) > 9 else 2
    fo, fn = frames(off), frames(on)
    ticks = list(range(first, last + 1, step))
    rows = (len(ticks) + cols - 1) // cols
    cw, ch = w * sc, h * sc
    s = Image.new("RGB", (cw * cols, (ch * 2 + 12) * rows), (20, 20, 26))
    d = ImageDraw.Draw(s)
    for k, t in enumerate(ticks):
        r, c = divmod(k, cols)
        for j, fs in enumerate((fo, fn)):
            if t in fs:
                im = Image.open(fs[t]).convert("RGB").crop((x, y, x + w, y + h)).resize((cw, ch), Image.NEAREST)
                s.paste(im, (c * cw, r * (ch * 2 + 12) + j * ch))
        d.text((c * cw + 3, r * (ch * 2 + 12) + ch * 2 + 1), f"t{t} (off above, on below)", fill=(255, 255, 120))
    s.save(out)


if __name__ == "__main__":
    main()
