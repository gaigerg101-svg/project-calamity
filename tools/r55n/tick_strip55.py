"""Run 55 lane N: a per-tick strip of an in-game look capture at 1x (tools/r50/tick_strip.py's --shots mode, labelled from the capture's own
states.txt: every cell = one game tick, its label = tick, clip, drawing; yellow = a new drawing this tick, grey = held).
python tools/r55n/tick_strip55.py --shots=<dir with tick_NNNN.png + states.txt> --crop=x,y,w,h --ticks=a:b --out=<png> [--wrap=12] [--title=..]
Several rows: repeat --shots/--crop/--title as ;-separated lists (each list item one capture: old above new)."""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image, ImageDraw

BG = (40, 44, 58, 255)


def main() -> None:
    o = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
    shots = o["shots"].split(";")
    crops = o["crop"].split(";")
    titles = o.get("title", ";".join(Path(s).name for s in shots)).split(";")
    tks = o["ticks"].split(";")
    wrap = int(o.get("wrap", 12))
    rows = []
    for k, sd in enumerate(shots):
        t0, t1 = (int(v) for v in tks[min(k, len(tks) - 1)].split(":"))
        cr = [int(v) for v in crops[min(k, len(crops) - 1)].split(",")]
        st = {}
        sp = Path(sd) / "states.txt"
        if sp.exists():
            for ln in sp.read_text(encoding="utf-8").splitlines():
                p = ln.split()
                if len(p) >= 5:
                    st[int(p[0])] = (p[3], p[4])
        cells, labs, new = [], [], []
        prev = None
        for t in range(t0, t1):
            f = Path(sd) / f"tick_{t:04d}.png"
            if not f.exists():
                break
            im = Image.open(f).convert("RGBA").crop((cr[0], cr[1], cr[0] + cr[2], cr[1] + cr[3]))
            cl, fi = st.get(t, ("?", "?"))
            cells.append(im)
            labs.append(f"{t} {cl[:9]}#{fi}")
            new.append((cl, fi) != prev)
            prev = (cl, fi)
        rows.append((titles[min(k, len(titles) - 1)], cells, labs, new))
    cw = max(c.width for _, cs, _, _ in rows for c in cs)
    ch = max(c.height for _, cs, _, _ in rows for c in cs)
    nw = max((len(cs) + wrap - 1) // wrap for _, cs, _, _ in rows)
    band = 11 + ch + 11
    W = wrap * (cw + 1) + 1
    H = nw * len(rows) * band + 4
    sheet = Image.new("RGBA", (W, H), BG)
    d = ImageDraw.Draw(sheet)
    y = 2
    for w in range(nw):
        for name, cs, labs, new in rows:
            d.text((2, y), f"{name}", fill=(220, 220, 220, 255))
            for k in range(wrap):
                i = w * wrap + k
                if i >= len(cs):
                    break
                x = 1 + k * (cw + 1)
                sheet.alpha_composite(cs[i], (x, y + 11))
                d.text((x + 1, y + 11 + ch), labs[i], fill=(255, 230, 90, 255) if new[i] else (130, 130, 150, 255))
            y += band
    Path(o["out"]).parent.mkdir(parents=True, exist_ok=True)
    sheet.save(o["out"])
    print(o["out"], sheet.size)


if __name__ == "__main__":
    main()
