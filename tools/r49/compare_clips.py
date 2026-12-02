#!/usr/bin/env python3
"""Run 49 lead: two Rimefang clips side by side for the eye (the method gate and every rig clip's merge).

  python tools/r49/compare_clips.py <old.json> <new.json> <out_dir> [--name=rake]

Writes <out_dir>/<name>_sheet_3x.png (every drawing of each clip at 3x, old row on top, its hold under each cell) and
<out_dir>/<name>_strip_1x.png (both clips at 1x, one column per game tick for the first 60 ticks: what the eye sees in play, holds expanded),
plus <out_dir>/<name>_strip_1x.gif (both clips animated at 60 fps side by side, holds as frame durations).
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw

BG = (40, 44, 58, 255)


def load(j: Path) -> tuple[list[Image.Image], list[int], dict]:
    d = json.loads(j.read_text(encoding="utf-8"))
    im = Image.open(j.with_suffix(".png")).convert("RGBA")
    cw, ch = int(d["cell"][0]), int(d["cell"][1])
    cols = max(1, im.width // cw)
    fr = [im.crop(((i % cols) * cw, (i // cols) * ch, (i % cols + 1) * cw, (i // cols + 1) * ch)) for i in range(int(d["frames"]))]
    return fr, [int(h) for h in d["holds"]], d


def on_bg(c: Image.Image) -> Image.Image:
    b = Image.new("RGBA", c.size, BG)
    b.alpha_composite(c)
    return b


def main() -> int:
    a, b, out = Path(sys.argv[1]), Path(sys.argv[2]), Path(sys.argv[3])
    name = next((x[7:] for x in sys.argv[4:] if x.startswith("--name=")), b.stem)
    out.mkdir(parents=True, exist_ok=True)
    clips = [load(a), load(b)]
    cw = max(c[0][0].width for c in clips)
    ch = max(c[0][0].height for c in clips)
    n = max(len(c[0]) for c in clips)
    lab = 12
    sheet = Image.new("RGBA", (n * cw * 3, 2 * (ch * 3 + lab)), BG)
    dr = ImageDraw.Draw(sheet)
    for r, (fr, holds, d) in enumerate(clips):
        y0 = r * (ch * 3 + lab)
        ev = {int(v): k for k, v in d["events"].items()}
        for i, f in enumerate(fr):
            sheet.paste(on_bg(f).resize((f.width * 3, f.height * 3), Image.NEAREST), (i * cw * 3, y0))
            dr.text((i * cw * 3 + 4, y0 + ch * 3), f"{i} h{holds[i]} {ev.get(i, '')}", fill=(230, 230, 230, 255))
    sheet.save(out / f"{name}_sheet_3x.png")
    # 1x per-tick strip and gif
    ticks = 60
    strip = Image.new("RGBA", (ticks * cw // 2, 2 * ch), BG)
    seqs = []
    for fr, holds, _ in clips:
        s: list[Image.Image] = []
        for f, h in zip(fr, holds):
            s += [f] * h
        seqs.append(s)
    for r, s in enumerate(seqs):
        for t in range(0, min(ticks, len(s)), 2):
            strip.alpha_composite(s[t], (t // 2 * cw // 2 - cw // 4, r * ch)) if False else None
    # simpler and honest: every 2nd tick as its own cell, half-size spacing would overlap, so a grid instead
    cols = 15
    grid = Image.new("RGBA", (cols * cw, 2 * ((ticks // 2 + cols - 1) // cols) * ch), BG)
    rows_per = (ticks // 2 + cols - 1) // cols
    for r, s in enumerate(seqs):
        for k, t in enumerate(range(0, ticks, 2)):
            f = s[min(t, len(s) - 1)]
            grid.alpha_composite(f, ((k % cols) * cw, (r * rows_per + k // cols) * ch))
    grid.save(out / f"{name}_strip_1x.png")
    L = max(len(s) for s in seqs)
    frames = []
    for t in range(L + 20):
        fimg = Image.new("RGBA", (2 * cw, ch), BG)
        for r, s in enumerate(seqs):
            fimg.alpha_composite(s[min(t, len(s) - 1)], (r * cw, 0))
        frames.append(fimg.convert("P", palette=Image.ADAPTIVE))
    frames[0].save(out / f"{name}_strip_1x.gif", save_all=True, append_images=frames[1:], duration=17, loop=0)
    print(f"wrote {out / (name + '_sheet_3x.png')} ({len(clips[0][0])} vs {len(clips[1][0])} drawings; ticks {len(seqs[0])} vs {len(seqs[1])})")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
