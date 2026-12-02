"""Run 61 D: a 1x per-tick strip of one kind filmed in game (tools/r55a/look_a.tscn --every=1), today (row OFF) above R61 (row ON), from the
Nth tell start of each film (aligned), every tick, 12 a row. python tools/r61d/kind_strip.py <off dir> <on dir> <out png> --box=x0,y0,x1,y1 [--n=2] [--len=60] [--from=tell|attack] [--pre=0]"""
import sys
from pathlib import Path

from PIL import Image, ImageDraw


def starts(d: Path, state: str) -> list[int]:
    out, prev = [], None
    for ln in (d / "states.txt").read_text().splitlines():
        r = ln.split()
        if not r:
            continue
        if r[1] == state and prev != state:
            out.append(int(r[0]))
        prev = r[1]
    return out


def main() -> None:
    a = sys.argv[1:]
    off, on, out = Path(a[0]), Path(a[1]), Path(a[2])
    opt = {k[2:].split("=")[0]: k.split("=", 1)[1] for k in a[3:] if k.startswith("--")}
    box = tuple(int(v) for v in opt["box"].split(","))
    n, ln, st, pre = int(opt.get("n", 2)), int(opt.get("len", 60)), opt.get("from", "tell"), int(opt.get("pre", 0))
    w, h = box[2] - box[0], box[3] - box[1]
    per = 12
    rows = []
    for lab, d in (("TODAY (R61 SNOW OFF)", off), ("R61 SNOW ON", on)):
        s = starts(d, st)
        t0 = s[min(n, len(s)) - 1] - pre
        rows.append((lab, t0, [Image.open(d / f"tick_{t:04d}.png").convert("RGB").crop(box) for t in range(t0, t0 + ln) if (d / f"tick_{t:04d}.png").exists()]))
    nrow = (ln + per - 1) // per
    img = Image.new("RGB", (per * (w + 1), 2 * (nrow * (h + 1) + 12)), (20, 22, 30))
    dr = ImageDraw.Draw(img)
    y = 0
    for lab, t0, cells in rows:
        dr.text((2, y), f"{lab}: ticks {t0}..{t0 + ln - 1} from the {st} start (every tick, 1x)", fill=(230, 230, 230))
        y += 12
        for i, c in enumerate(cells):
            img.paste(c, ((i % per) * (w + 1), y + (i // per) * (h + 1)))
        y += nrow * (h + 1)
    img.save(out)
    print("wrote", out, img.size)


if __name__ == "__main__":
    main()
