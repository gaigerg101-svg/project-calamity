#!/usr/bin/env python3
"""Run 50 lead: a per-tick strip of one or more Rimefang clips, as PLAYED (one cell per game tick at 1x, holds expanded).

  python tools/r50/tick_strip.py <clip.json> [<clip2.json> ...] --out=<png> [--tempo=holds|first|learned] [--ticks=0:120]
                                 [--wrap=60] [--shots=<dir of in-game per-tick PNGs>] [--crop=x,y,w,h for shots]

--tempo=holds plays the clip by its own holds (sum of holds = ticks); first/learned play the clip's `tempo` [tell, strike, recover]
ticks with the game's own segment stretch (r46_look.gd _a_frame: segment k = t / segment ticks, frame by cumulative holds).
Rows: each clip in order (old above new), wrapped every --wrap ticks. Under every cell: the drawing index; a run of the same index
is a hold, a cell whose index changes is outlined yellow when its part pixels jump (moved bbox > 6 px). Read the strip, not a GIF.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw

BG = (40, 44, 58, 255)
LAB = 9


def load(j: Path) -> tuple[list[Image.Image], dict]:
    d = json.loads(j.read_text(encoding="utf-8"))
    im = Image.open(j.with_suffix(".png")).convert("RGBA")
    cw, ch = int(d["cell"][0]), int(d["cell"][1])
    cols = max(1, im.width // cw)
    fr = [im.crop(((i % cols) * cw, (i // cols) * ch, (i % cols + 1) * cw, (i // cols + 1) * ch)) for i in range(int(d["frames"]))]
    return fr, d


def seg_frame(d: dict, seg: str, k: float) -> int:
    n = int(d["frames"])
    ev = d.get("events", {})
    te = int(ev.get("tell_end", 0))
    so = int(ev.get("strike_off", te))
    re_ = int(ev.get("recover_end", n - 1))
    lo, hi = 0, max(0, te - 1)
    if seg == "strike":
        lo, hi = te, max(te, so - 1)
    elif seg == "recover":
        lo, hi = so, max(so, re_)
    lo = min(max(lo, 0), n - 1)
    hi = min(max(hi, lo), n - 1)
    holds = d.get("holds", [])
    hv = [float(holds[i]) if i < len(holds) else 1.0 for i in range(lo, hi + 1)]
    want, acc = k * sum(hv), 0.0
    for off, h in enumerate(hv):
        acc += h
        if want < acc:
            return lo + off
    return hi


def played(d: dict, tempo: str) -> list[int]:
    if tempo == "holds" or "tempo" not in d:
        out: list[int] = []
        for i, h in enumerate(d.get("holds", [1] * int(d["frames"]))):
            out += [i] * max(1, int(h))
        return out
    t3 = d["tempo"][tempo]
    out = []
    for seg, n in zip(("tell", "strike", "recover"), t3):
        n = int(n)
        out += [seg_frame(d, seg, t / max(1, n)) for t in range(n)]
    return out


def bbox_union(frames: list[Image.Image]) -> tuple[int, int, int, int]:
    x0 = y0 = 10 ** 6
    x1 = y1 = 0
    for f in frames:
        b = f.getchannel("A").getbbox()
        if b:
            x0, y0, x1, y1 = min(x0, b[0]), min(y0, b[1]), max(x1, b[2]), max(y1, b[3])
    return (x0, y0, x1, y1) if x1 > x0 else (0, 0, frames[0].width, frames[0].height)


def main() -> int:
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    opt = {a.split("=", 1)[0][2:]: (a.split("=", 1)[1] if "=" in a else "1") for a in sys.argv[1:] if a.startswith("--")}
    out = Path(opt.get("out", "tick_strip.png"))
    tempo = opt.get("tempo", "holds")
    wrap = int(opt.get("wrap", "60"))
    t0, t1 = 0, 10 ** 6
    if "ticks" in opt:
        a, b = opt["ticks"].split(":")
        t0, t1 = int(a or 0), int(b or 10 ** 6)
    rows: list[tuple[str, list[Image.Image], list[str]]] = []
    for j in args:
        fr, d = load(Path(j))
        seq = played(d, tempo)[t0:t1]
        bx = bbox_union(fr)
        cells = [fr[i].crop(bx) for i in seq]
        labels = [str(i) for i in seq]
        rows.append((f"{Path(j).parent.name}/{Path(j).stem} [{tempo}] {len(seq)} ticks", cells, labels))
        holdrun = []
        run = 1
        for k in range(1, len(seq) + 1):
            if k < len(seq) and seq[k] == seq[k - 1]:
                run += 1
            else:
                holdrun.append(run)
                run = 1
        print(f"{Path(j).stem} [{tempo}]: {len(seq)} ticks, {len(set(seq))} drawings, holds as played {holdrun}")
    if "shots" in opt:
        sh = sorted(Path(opt["shots"]).glob("*.png"))[t0:t1]
        cr = [int(v) for v in opt["crop"].split(",")] if "crop" in opt else None
        cells = []
        for p in sh:
            im = Image.open(p).convert("RGBA")
            cells.append(im.crop((cr[0], cr[1], cr[0] + cr[2], cr[1] + cr[3])) if cr else im)
        rows.append((f"in-game {opt['shots']} {len(cells)} ticks", cells, [str(i) for i in range(len(cells))]))
    if not rows:
        print(__doc__)
        return 2
    cw = max(c.width for _, cells, _ in rows for c in cells)
    chh = max(c.height for _, cells, _ in rows for c in cells)
    nwrap = max((len(cells) + wrap - 1) // wrap for _, cells, _ in rows)
    W = min(wrap, max(len(c) for _, c, _ in rows)) * (cw + 1) + 1
    band = 12 + chh + LAB + 2
    H = nwrap * len(rows) * band + 4
    sheet = Image.new("RGBA", (W, H), BG)
    dr = ImageDraw.Draw(sheet)
    y = 2
    for w in range(nwrap):
        for name, cells, labels in rows:
            dr.text((2, y), f"{name}  t{t0 + w * wrap}+", fill=(220, 220, 220, 255))
            for k in range(wrap):
                i = w * wrap + k
                if i >= len(cells):
                    break
                x = 1 + k * (cw + 1)
                sheet.alpha_composite(cells[i], (x, y + 12))
                same = i > 0 and labels[i] == labels[i - 1]
                dr.text((x + 1, y + 12 + chh), labels[i], fill=(120, 120, 140, 255) if same else (255, 230, 90, 255))
            y += band
    out.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out)
    print(f"wrote {out} ({sheet.width}x{sheet.height})")
    return 0


if __name__ == "__main__":
    sys.exit(main())
