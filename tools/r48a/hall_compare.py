"""Run 48 lane A item 3: a staged Hall clip beside Run 47's (no Godot).

  python tools/r48a/hall_compare.py <clip> [<clip> ...] --old=<dir with Run 47's built desire_r47.png/json> [--new=assets/bosses/desire_r47] [--out=proofs/r48/a/hall]

Per clip: <clip>_3x.png (each drawing as played, in order, with its atlas index and hold; Run 47 above, R48 below) and <clip>_1x.png (the move at its
real ticks, one cell per tick, 1x: Run 47 row above, R48 row below), and a line: drawings, the largest neighbour step (the meter's _diff), the
steps >= 70 % on a 1-2 tick drawing.
"""
from __future__ import annotations

import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
for p in ("tools/r47", "tools/r46"):
    sys.path.insert(0, str(ROOT / p))
import clip_compare as CC  # noqa: E402
import fluid_meter as FM  # noqa: E402

BG = (52, 48, 66, 255)


def runs(m: list[int]) -> list[list[int]]:
    out: list[list[int]] = []
    for v in m:
        if out and out[-1][0] == v:
            out[-1][1] += 1
        else:
            out.append([v, 1])
    return out


def cellimg(at: CC.Atlas2, i: int) -> Image.Image:
    c = Image.fromarray(np.ascontiguousarray(at.cell(i)))
    bg = Image.new("RGBA", c.size, BG)
    bg.alpha_composite(c)
    return bg


def stats(at: CC.Atlas2, m: list[int]) -> str:
    r = runs(m)
    steps = [FM._diff(at.cell(a[0]), at.cell(b[0])) for a, b in zip(r, r[1:])]
    big = sum(1 for (a, b), d in zip(zip(r, r[1:]), steps) if d >= 70 and (a[1] <= 2 or b[1] <= 2))
    return f"{len(r)} drawings, max step {max(steps):.1f} %, >=70 % on a 1-2 tick drawing: {big}"


def main(argv: list[str]) -> int:
    o = dict(a[2:].split("=", 1) for a in argv[1:] if a.startswith("--") and "=" in a)
    old = CC.Atlas2(Path(o["old"]))
    new = CC.Atlas2(ROOT / o.get("new", "assets/bosses/desire_r47"))
    out = ROOT / o.get("out", "proofs/r48/a/hall")
    out.mkdir(parents=True, exist_ok=True)
    for clip in [a for a in argv[1:] if not a.startswith("--")]:
        mo, _ = old.new_map(clip)
        mn, _ = new.new_map(clip)
        print(f"{clip}: R47 {stats(old, mo)} | R48 {stats(new, mn)}")
        # 3x sheet
        s = 3
        ro, rn = runs(mo), runs(mn)
        cols = max(len(ro), len(rn))
        cw, ch = 160 * s, 128 * s
        img = Image.new("RGBA", (cols * cw, 2 * (ch + 16)), (24, 22, 34, 255))
        d = ImageDraw.Draw(img)
        for row, (at, rr, tag) in enumerate(((old, ro, "R47"), (new, rn, "R48"))):
            y0 = row * (ch + 16)
            for k, (i, h) in enumerate(rr):
                img.paste(cellimg(at, i).resize((cw, ch), Image.NEAREST), (k * cw, y0 + 16))
                d.text((k * cw + 3, y0 + 2), f"{tag} #{i} x{h}t", fill=(235, 235, 245, 255))
        img.save(out / f"{clip}_3x.png")
        # 1x strip, one cell per tick
        n = max(len(mo), len(mn))
        strip = Image.new("RGBA", (n * 161, 2 * 129 + 14), (24, 22, 34, 255))
        d = ImageDraw.Draw(strip)
        for row, (at, m) in enumerate(((old, mo), (new, mn))):
            for t, i in enumerate(m):
                strip.paste(cellimg(at, i), (t * 161, 14 + row * 129))
        for t in range(n):
            d.text((t * 161 + 2, 1), f"t{t}", fill=(200, 200, 215, 255))
        strip.save(out / f"{clip}_1x.png")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
