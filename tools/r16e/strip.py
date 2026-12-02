#!/usr/bin/env python3
"""Run 16 lane E: contact sheets of a cutscene's frames (tools/r16e/e_shots.tscn), every frame at its own size with its tick number.
  python tools/r16e/strip.py proofs/r16/e/_frames/c2 c2_ proofs/r16/e/c2 [--cols 4] [--rows 3] [--scale 1]
Writes <out>_01.png, <out>_02.png, ... (cols x rows frames each), stamped with the commit. A proof tool; no game asset."""
import glob
import subprocess
import sys

from PIL import Image, ImageDraw


def main() -> None:
    src, prefix, out = sys.argv[1], sys.argv[2], sys.argv[3]
    cols, rows, scale = 4, 3, 1
    a = sys.argv[4:]
    for i in range(0, len(a) - 1, 2):
        if a[i] == "--cols":
            cols = int(a[i + 1])
        elif a[i] == "--rows":
            rows = int(a[i + 1])
        elif a[i] == "--scale":
            scale = int(a[i + 1])
    files = sorted(glob.glob(f"{src}/{prefix}*.png"))
    try:
        head = subprocess.check_output(["git", "rev-parse", "--short", "HEAD"], text=True).strip()
    except Exception:
        head = "?"
    per = cols * rows
    n = 0
    for s in range(0, len(files), per):
        chunk = files[s:s + per]
        ims = [Image.open(f).convert("RGB") for f in chunk]
        w, h = ims[0].size
        w, h = w * scale, h * scale
        sheet = Image.new("RGB", (cols * w, rows * h + 12), (11, 9, 18))
        d = ImageDraw.Draw(sheet)
        for i, im in enumerate(ims):
            x, y = (i % cols) * w, (i // cols) * h
            sheet.paste(im.resize((w, h), Image.NEAREST) if scale != 1 else im, (x, y))
            tag = chunk[i].replace("\\", "/").split("/")[-1][len(prefix):-4]
            d.rectangle([x, y, x + 30, y + 11], fill=(11, 9, 18))
            d.text((x + 2, y), tag, fill=(248, 242, 224))
        d.text((2, rows * h), f"{prefix} every frame is one 12 fps step (5 ticks); commit {head}", fill=(181, 180, 208))
        n += 1
        name = f"{out}_{n:02d}.png"
        sheet.save(name)
        print(name, sheet.size, len(chunk))


if __name__ == "__main__":
    main()
