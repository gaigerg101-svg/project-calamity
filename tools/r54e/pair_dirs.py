#!/usr/bin/env python3
"""Run 54 lane E: the same tick range of two in-game captures (tools/r52e/look_e.tscn or tools/r54e/look_e54.tscn --every=1: tick_NNNN.png +
states.txt) as rows, one cell per game tick at 1x (or --scale), each cell labelled state+state_f:drawing. Use: a clip OFF above ON.
  python tools/r54e/pair_dirs.py --a=<dir> --b=<dir> --labels=R52,R54 --crop=x,y,w,h --ticks=t0:t1 [--ticks_b=t0:t1] --wrap=14 --scale=1 --out=<png>
"""
import sys
from pathlib import Path
from PIL import Image, ImageDraw


def states(d: Path) -> dict:
    s = {}
    p = d / "states.txt"
    if p.exists():
        for ln in p.read_text().splitlines():
            q = ln.split()
            if len(q) >= 5:
                s[int(q[0])] = f"{q[1][:3]}{q[2]}:{q[4]}"
    return s


def main() -> None:
    o = dict(a.lstrip("-").split("=", 1) for a in sys.argv[1:])
    cr = [int(v) for v in o["crop"].split(",")]
    sc = int(o.get("scale", 1))
    wrap = int(o.get("wrap", 14))
    labels = o.get("labels", "A,B").split(",")
    ta = [int(v) for v in o["ticks"].split(":")]
    tb = [int(v) for v in o.get("ticks_b", o["ticks"]).split(":")]
    rows = [(labels[0], Path(o["a"]), ta), (labels[1], Path(o["b"]), tb)]
    cw, ch = cr[2] * sc, cr[3] * sc
    lab = 10
    nrow = sum((t[1] - t[0] + wrap - 1) // wrap for _, _, t in rows)
    W = 80 + wrap * (cw + 2)
    H = nrow * (ch + lab + 2) + 12
    img = Image.new("RGB", (W, H), (20, 16, 28))
    dr = ImageDraw.Draw(img)
    y = 0
    for label, d, (t0, t1) in rows:
        st = states(d)
        for k in range(t0, t1, wrap):
            if k == t0:
                dr.text((2, y + ch // 2), label, fill=(255, 255, 255))
            for j, t in enumerate(range(k, min(k + wrap, t1))):
                f = d / f"tick_{t:04d}.png"
                if not f.exists():
                    continue
                im = Image.open(f).convert("RGB").crop((cr[0], cr[1], cr[0] + cr[2], cr[1] + cr[3]))
                if sc != 1:
                    im = im.resize((cw, ch), Image.NEAREST)
                x = 80 + j * (cw + 2)
                img.paste(im, (x, y))
                dr.text((x + 1, y + ch), st.get(t, ""), fill=(200, 200, 200))
            y += ch + lab + 2
        y += 6
    img.save(o["out"])
    print("wrote", o["out"], img.size)


main()
