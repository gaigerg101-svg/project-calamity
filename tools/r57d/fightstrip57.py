"""Run 57 lane D: per-tick strips of the REAL fight filmed in game by lane W's tools/r57w/grey_film.tscn (run in D's worktree with the rig player
present = the drawn boss; W's own films = the grey stand-in), every tick a cell at 1x, D's row above W's grey row of the same move. W's film saves
the viewport's LINEAR image (no to_srgb8): both are converted to sRGB here (the curve ColliderDump.to_srgb8 applies), so the cells show what the
screen shows.
python tools/r57d/fightstrip57.py <D film dir> <W film dir or -> <out png> [--crop=x,y,w,h] [--wrap=16] [--max=120]"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw


def srgb(im: Image.Image) -> Image.Image:
    a = np.asarray(im.convert("RGB")).astype(np.float32) / 255.0
    b = np.where(a <= 0.0031308, a * 12.92, 1.055 * np.power(a, 1 / 2.4) - 0.055)
    return Image.fromarray((np.clip(b, 0, 1) * 255 + 0.5).astype(np.uint8))


def frames(d: Path) -> list[Path]:
    return sorted(p for p in d.glob("*.png") if p.stem.isdigit())


def main() -> None:
    dd, wd, out = Path(sys.argv[1]), sys.argv[2], Path(sys.argv[3])
    opt = {a[2:].split("=")[0]: a.split("=", 1)[1] for a in sys.argv[4:] if a.startswith("--")}
    x, y, w, h = (int(v) for v in opt.get("crop", "120,90,400,240").split(","))
    wrap, mx = int(opt.get("wrap", "16")), int(opt.get("max", "120"))
    rows = [("D drawn (rig player) " + str(dd), frames(dd)[:mx])]
    if wd != "-" and Path(wd).exists():
        rows.append(("W grey " + wd, frames(Path(wd))[:mx]))
    n = max(len(r[1]) for r in rows)
    lines = (n + wrap - 1) // wrap
    W = wrap * (w + 2) + 2
    H = lines * len(rows) * (h + 12) + 14 * lines + 4
    g = Image.new("RGB", (W, H), (30, 28, 36))
    dr = ImageDraw.Draw(g)
    yy = 2
    for li in range(lines):
        dr.text((4, yy), f"ticks {li * wrap}..{li * wrap + wrap - 1}", fill=(240, 230, 120))
        yy += 12
        for label, fs in rows:
            for k in range(wrap):
                i = li * wrap + k
                if i >= len(fs):
                    break
                cx = 2 + k * (w + 2)
                g.paste(srgb(Image.open(fs[i])).crop((x, y, x + w, y + h)), (cx, yy))
                dr.text((cx + 2, yy + h), f"{i}", fill=(200, 200, 200))
            yy += h + 12
        yy += 2
    out.parent.mkdir(parents=True, exist_ok=True)
    g.save(out)
    print("strip", out, g.size)


if __name__ == "__main__":
    main()
