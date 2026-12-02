#!/usr/bin/env python3
"""Run 56 lane A: strips from an IN-GAME per-tick film (one 640x360 PNG per tick, walkthrough --still_ticks=1 names them <tick>_<ctx>.png,
look_a --every=1 names them tick_NNNN.png).

  python tools/r56a/strip56.py index <dir> <out.png> [--every=30] [--ctx=story_training] [--scale=4]
        a thumbnail contact sheet (1/scale size) every N ticks with the tick under each: find the moments
  python tools/r56a/strip56.py strip <dir> <out.png> --ticks=a:b --crop=x,y,w,h [--wrap=30] [--x3=1] [--ctx=...]
        every tick from a to b (inclusive) at 1x, cropped, wrapped every --wrap cells, the tick under each cell; a cell whose crop is
        identical to the previous tick's is marked with a grey dot (a HOLD), and the run of identical ticks is counted (the longest hold)
  python tools/r56a/strip56.py pair <dirA> <dirB> <out.png> --ticksA=a:b --ticksB=c:d --crop=x,y,w,h [--cropB=...] [--wrap=30]
        two strips one above the other (A = today / OFF, B = the fix / ON), aligned at their first ticks
  python tools/r56a/strip56.py holds <dir> --ticks=a:b --crop=x,y,w,h
        prints the holds (runs of identical crops) and the changed-pixel share per tick: numbers before pictures
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

from PIL import Image, ImageDraw

BG = (24, 26, 34, 255)
LAB = 10


def frames(d: Path, ctx: str = "") -> dict[int, Path]:
    out: dict[int, Path] = {}
    for p in d.iterdir():
        m = re.match(r"^(?:tick_)?(\d+)(?:_(.*))?\.png$", p.name)
        if not m:
            continue
        if ctx and (m.group(2) or "") != ctx:
            continue
        out[int(m.group(1))] = p
    return out


def rng(s: str) -> tuple[int, int]:
    a, b = s.split(":")
    return int(a), int(b)


def crop_of(s: str) -> tuple[int, int, int, int]:
    x, y, w, h = (int(v) for v in s.split(","))
    return x, y, w, h


def cam_track(fr: dict[int, Path], a: int, b: int, band: tuple[int, int]) -> dict[int, int]:
    """The camera's x drift from tick a, per tick: each frame's ground band (rows band) matched to the previous frame's within +-16 px."""
    import numpy as np
    off = {a: 0}
    prev = None
    acc = 0
    for t in range(a, b + 1):
        p = fr.get(t)
        if p is None:
            off[t] = acc
            continue
        g = np.asarray(Image.open(p).convert("L")).astype(np.int32)[band[0]:band[1], :]
        if prev is not None:
            best, bs = 0, 1e18
            for s in range(-16, 17):
                a1 = prev[:, 40 + s:600 + s]
                b1 = g[:, 40:600]
                d = float(np.abs(a1 - b1).mean())
                if d < bs:
                    bs, best = d, s
            acc += best
        off[t] = acc
        prev = g
    return off


def cells(fr: dict[int, Path], a: int, b: int, cr: tuple[int, int, int, int], track: dict[int, int] | None = None) -> list[tuple[int, Image.Image | None]]:
    x, y, w, h = cr
    out = []
    for t in range(a, b + 1):
        p = fr.get(t)
        dx = -track.get(t, 0) if track else 0  # the content moved left by the camera's drift: the crop follows it
        out.append((t, Image.open(p).convert("RGBA").crop((x + dx, y, x + dx + w, y + h)) if p else None))
    return out


def holds(cl: list[tuple[int, Image.Image | None]]) -> tuple[list[int], list[float]]:
    runs: list[int] = []
    share: list[float] = []
    prev = None
    run = 0
    for _t, im in cl:
        if im is None:
            share.append(-1.0)
            continue
        if prev is not None and im.tobytes() == prev.tobytes():
            run += 1
            share.append(0.0)
        else:
            if prev is not None:
                a, b = prev.tobytes(), im.tobytes()
                diff = sum(1 for i in range(0, len(a), 4) if a[i:i + 4] != b[i:i + 4])
                share.append(diff / (im.width * im.height))
            else:
                share.append(0.0)
            if run:
                runs.append(run + 1)
            run = 0
        prev = im
    if run:
        runs.append(run + 1)
    return runs, share


def draw_strip(cl: list[tuple[int, Image.Image | None]], wrap: int, title: str = "") -> Image.Image:
    w = max((im.width for _t, im in cl if im is not None), default=32)
    h = max((im.height for _t, im in cl if im is not None), default=32)
    cols = min(wrap, len(cl))
    nrows = (len(cl) + wrap - 1) // wrap
    top = LAB + 2 if title else 0
    sheet = Image.new("RGBA", (cols * (w + 1), top + nrows * (h + LAB + 1)), BG)
    dr = ImageDraw.Draw(sheet)
    if title:
        dr.text((2, 0), title, fill=(230, 230, 230, 255))
    prev = None
    for i, (t, im) in enumerate(cl):
        cx, cy = (i % wrap) * (w + 1), top + (i // wrap) * (h + LAB + 1)
        if im is not None:
            sheet.paste(im, (cx, cy))
            same = prev is not None and im.tobytes() == prev.tobytes()
            dr.text((cx + 1, cy + h), str(t), fill=(150, 150, 150, 255) if same else (255, 230, 120, 255))
            prev = im
        else:
            dr.text((cx + 1, cy + h), f"{t}-", fill=(255, 80, 80, 255))
    return sheet


def save(sheet: Image.Image, out: Path, x3: bool) -> None:
    out.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out)
    if x3:
        sheet.resize((sheet.width * 3, sheet.height * 3), Image.NEAREST).save(out.with_name(out.stem + "_3x.png"))


def main() -> int:
    a = sys.argv[1:]
    cmd = a[0]
    opt = {k[2:].split("=")[0]: k.split("=", 1)[1] for k in a if k.startswith("--") and "=" in k}
    pos = [v for v in a[1:] if not v.startswith("--")]
    if cmd == "index":
        d, out = Path(pos[0]), Path(pos[1])
        fr = frames(d, opt.get("ctx", ""))
        ev, sc = int(opt.get("every", "30")), int(opt.get("scale", "4"))
        ts = [t for t in sorted(fr) if t % ev == 0]
        tw, th = 640 // sc, 360 // sc
        cols = 8
        sheet = Image.new("RGBA", (cols * (tw + 1), ((len(ts) + cols - 1) // cols) * (th + LAB + 1)), BG)
        dr = ImageDraw.Draw(sheet)
        for i, t in enumerate(ts):
            im = Image.open(fr[t]).convert("RGBA").resize((tw, th), Image.NEAREST)
            cx, cy = (i % cols) * (tw + 1), (i // cols) * (th + LAB + 1)
            sheet.paste(im, (cx, cy))
            dr.text((cx + 1, cy + th), f"{t} {fr[t].stem.split('_', 1)[-1][:18]}", fill=(255, 230, 120, 255))
        save(sheet, out, False)
        print(f"index: {len(ts)} thumbs -> {out}")
        return 0
    if cmd in ("strip", "holds"):
        d = Path(pos[0])
        fr = frames(d, opt.get("ctx", ""))
        t0, t1 = rng(opt["ticks"])
        tr = cam_track(fr, t0, t1, tuple(int(v) for v in opt["track"].split(","))) if opt.get("track") else None
        cl = cells(fr, t0, t1, crop_of(opt["crop"]), tr)
        runs, share = holds(cl)
        print(f"ticks {t0}-{t1}: {sum(1 for _t, im in cl if im is not None)} frames, holds (runs of identical crops) max {max(runs) if runs else 1}, "
              f"runs > 12: {sum(1 for r in runs if r > 12)}, median change {sorted(s for s in share if s >= 0)[len(share) // 2] if share else 0:.3f}")
        if cmd == "strip":
            save(draw_strip(cl, int(opt.get("wrap", "30")), opt.get("title", "")), Path(pos[1]), opt.get("x3", "0") == "1")
            print("strip ->", pos[1])
        return 0
    if cmd == "pair":
        da, db, out = Path(pos[0]), Path(pos[1]), Path(pos[2])
        fa, fb = frames(da, opt.get("ctxA", "")), frames(db, opt.get("ctxB", ""))
        a0, a1 = rng(opt["ticksA"])
        b0, b1 = rng(opt["ticksB"])
        ca = cells(fa, a0, a1, crop_of(opt["crop"]))
        cb = cells(fb, b0, b1, crop_of(opt.get("cropB", opt["crop"])))
        wrap = int(opt.get("wrap", "30"))
        sa = draw_strip(ca, wrap, opt.get("titleA", "A (today / row OFF)"))
        sb = draw_strip(cb, wrap, opt.get("titleB", "B (row ON)"))
        sheet = Image.new("RGBA", (max(sa.width, sb.width), sa.height + sb.height + 4), BG)
        sheet.paste(sa, (0, 0))
        sheet.paste(sb, (0, sa.height + 4))
        save(sheet, out, opt.get("x3", "0") == "1")
        for nm, cl in (("A", ca), ("B", cb)):
            runs, _s = holds(cl)
            print(f"{nm}: holds max {max(runs) if runs else 1}, runs > 12: {sum(1 for r in runs if r > 12)}")
        print("pair ->", out)
        return 0
    print(__doc__)
    return 2


if __name__ == "__main__":
    sys.exit(main())
