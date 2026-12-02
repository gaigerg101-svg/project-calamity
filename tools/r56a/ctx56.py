#!/usr/bin/env python3
"""Run 56 lane A: an IN-CONTEXT inpaint source for a Mill Yard piece: a crop of lane B's style frame with the piece's place(s) masked and made
transparent (so the inpaint's background removal cuts the new pixels out), uploaded to PixelLab.

  python tools/r56a/ctx56.py <name> --box=x0,y0,x1,y1 --masks=a,b,c,d[;a,b,c,d...] --url=<upload url> [--frame=<png>]
Writes tools/r56a/src/my/<name>_{full,src,mask}.png and prints the two upload refs (src, mask) on one line."""
from __future__ import annotations

import json
import subprocess
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]


def main() -> int:
    name = sys.argv[1]
    opt = {a[2:].split("=")[0]: a.split("=", 1)[1] for a in sys.argv[2:] if a.startswith("--")}
    frame = Path(opt.get("frame", str(ROOT / "tools/r56a/src/my/style_frame_b_1x.png")))
    box = tuple(int(v) for v in opt["box"].split(","))
    masks = [tuple(int(v) for v in m.split(",")) for m in opt["masks"].split(";") if m]
    fr = Image.open(frame).convert("RGBA")
    full = fr.crop(box)
    src = full.copy()
    px = src.load()
    m = Image.new("RGB", full.size, (0, 0, 0))
    mp = m.load()
    for (a, b, c, d) in masks:
        for y in range(max(0, b), min(full.height, d)):
            for x in range(max(0, a), min(full.width, c)):
                px[x, y] = (0, 0, 0, 0)
                mp[x, y] = (255, 255, 255)
    out = ROOT / "tools/r56a/src/my"
    out.mkdir(parents=True, exist_ok=True)
    full.save(out / f"{name}_full.png")
    src.save(out / f"{name}_src.png")
    m.save(out / f"{name}_mask.png")
    refs = []
    for f in (f"{name}_src.png", f"{name}_mask.png"):
        r = subprocess.run(["curl", "-sS", "-F", f"file=@{(out / f).as_posix()}", opt["url"]], capture_output=True, text=True, timeout=60)
        refs.append(json.loads(r.stdout)["ref"])
    print(name, full.size, refs[0], refs[1])
    return 0


if __name__ == "__main__":
    sys.exit(main())
