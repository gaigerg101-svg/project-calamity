"""Run 55 lane A: an in-game per-tick strip of a look_a capture pair (the row OFF above ON), aligned on the Nth tell start of each, at 1x
(+ 3x): python tools/r55a/cap_strip.py <off dir> <on dir> <out png> --crop=x,y,w,h [--n=2] [--len=102] [--wrap=34] [--state=tell]"""
import sys
from pathlib import Path

from PIL import Image, ImageDraw


def starts(d: Path, state: str) -> list[int]:
    rows = [ln.split() for ln in (d / "states.txt").read_text().splitlines() if ln.strip()]
    out, prev = [], None
    for r in rows:
        if r[1] == state and prev != state:
            out.append(int(r[0]))
        prev = r[1]
    return out


def main():
    a = sys.argv[1:]
    off, on, out = Path(a[0]), Path(a[1]), Path(a[2])
    opt = {k[2:].split("=")[0]: k.split("=", 1)[1] for k in a[3:] if k.startswith("--")}
    x, y, w, h = (int(v) for v in opt["crop"].split(","))
    n, ln, wrap, st = int(opt.get("n", 2)), int(opt.get("len", 102)), int(opt.get("wrap", 34)), opt.get("state", "tell")
    rows = []
    for ri, (label, d) in enumerate(((opt.get("la", "OFF"), off), (opt.get("lb", "ON"), on))):
        s = starts(d, st) if "t0" not in opt else [int(opt["t0"])]
        nn = int(opt.get("n2", n)) if ri == 1 else n
        t0 = s[min(nn, len(s)) - 1]
        states = {int(r.split()[0]): r.split() for r in (d / "states.txt").read_text().splitlines() if r.strip()}
        cells = []
        for t in range(t0, t0 + ln):
            p = d / f"tick_{t:04d}.png"
            if p.exists():
                cells.append((Image.open(p).convert("RGB").crop((x, y, x + w, y + h)), states.get(t, ["", "?", "", "", ""])))
        rows.append((label, t0, cells))
    for scale, suffix in ((1, ""), (3, "_3x")):
        lines = sum((len(c) + wrap - 1) // wrap for _, _, c in rows)
        W, H = 40 + wrap * (w * scale + 1), lines * (h * scale + 11) + 8
        img = Image.new("RGB", (W, H), (20, 22, 30))
        dr = ImageDraw.Draw(img)
        yy = 0
        for label, t0, cells in rows:
            for k in range(0, len(cells), wrap):
                dr.text((2, yy + 2), label if k == 0 else "", fill=(255, 255, 255))
                for j, (c, st_) in enumerate(cells[k:k + wrap]):
                    if scale != 1:
                        c = c.resize((w * scale, h * scale), Image.NEAREST)
                    xx = 40 + j * (w * scale + 1)
                    img.paste(c, (xx, yy))
                    dr.text((xx + 1, yy + h * scale), f"{st_[1][:1]}{st_[4]}" if scale > 1 or (k + j) % 4 == 0 else "", fill=(200, 190, 120))
                yy += h * scale + 11
            yy += 4
        p = out.with_name(out.stem + suffix + out.suffix)
        img.save(p)
        print("wrote", p, img.size, "aligned at", [r[1] for r in rows])


if __name__ == "__main__":
    main()
