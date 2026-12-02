#!/usr/bin/env python3
"""Run 54 lane E: two per-tick runs of an in-game capture (tools/r52e/look_e.tscn --every=1: tick_NNNN.png + states.txt) side by side as rows,
one cell per game tick at 1x (wrapped), the tick's state + state_f under each cell. Use: one enemy's RED tell beside its GOLD tell.
  python tools/r54e/pair_strip.py --shots=<dir> --crop=x,y,w,h --a=<t0:t1> --b=<t0:t1> --labels=RED,GOLD --wrap=18 --out=<png> [--scale=1]
"""
import sys
from pathlib import Path
from PIL import Image, ImageDraw


def main() -> None:
    o = dict(a.lstrip("-").split("=", 1) for a in sys.argv[1:])
    d = Path(o["shots"])
    cr = [int(v) for v in o["crop"].split(",")]
    wrap = int(o.get("wrap", 18))
    sc = int(o.get("scale", 1))
    labels = o.get("labels", "A,B").split(",")
    states = {}
    sp = d / "states.txt"
    if sp.exists():
        for ln in sp.read_text().splitlines():
            p = ln.split()
            if len(p) >= 3:
                states[int(p[0])] = f"{p[1][:3]}{p[2]}"
    runs = []
    for key in ("a", "b"):
        t0, t1 = [int(v) for v in o[key].split(":")]
        runs.append(list(range(t0, t1)))
    cw, ch = cr[2] * sc, cr[3] * sc
    lab_h = 10
    n_rows = sum((len(r) + wrap - 1) // wrap for r in runs)
    W = wrap * (cw + 2) + 60
    H = n_rows * (ch + lab_h + 2) + len(runs) * 4
    out = Image.new("RGB", (W, H), (20, 16, 28))
    dr = ImageDraw.Draw(out)
    y = 0
    for ri, run in enumerate(runs):
        for k in range(0, len(run), wrap):
            dr.text((2, y + ch // 2), labels[ri] if k == 0 else "", fill=(255, 255, 255))
            for j, t in enumerate(run[k:k + wrap]):
                f = d / f"tick_{t:04d}.png"
                if not f.exists():
                    continue
                im = Image.open(f).convert("RGB").crop((cr[0], cr[1], cr[0] + cr[2], cr[1] + cr[3]))
                if sc != 1:
                    im = im.resize((cw, ch), Image.NEAREST)
                x = 60 + j * (cw + 2)
                out.paste(im, (x, y))
                dr.text((x + 1, y + ch), states.get(t, str(t)), fill=(200, 200, 200))
            y += ch + lab_h + 2
        y += 4
    out.save(o["out"])
    print("wrote", o["out"], out.size)


main()
