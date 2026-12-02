#!/usr/bin/env python3
"""Run 63 lane Z (Z2): THE CHASE filmed per tick (tools/r19b/cinema_shots.tscn --shot=chase --every=1), read as numbers and sheets.

  python tools/r63z/chase_audit.py <frames dir> [--out=<dir>] [--every=2] [--scale=0.5]

Per tick: the share of pixels that changed from the tick before (the whole frame) -> HELD runs (>= 12 ticks under 0.2 % changed: a held
picture / a dead stretch), POPS (a tick changing > 25 % that is not a listed cut), and the per-shot lengths from the tool's cut list.
Writes audit.json and contact sheets (every `every` ticks at `scale`, 8 columns, the tick number in the corner) as JPEG.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw


def main() -> int:
    src = Path(sys.argv[1])
    args = dict(a[2:].split("=", 1) for a in sys.argv[2:] if a.startswith("--") and "=" in a)
    out = Path(args.get("out", str(src / "audit")))
    every = int(args.get("every", "2"))
    scale = float(args.get("scale", "0.5"))
    out.mkdir(parents=True, exist_ok=True)
    files = sorted(src.glob("c_*.png"))
    cuts: list[int] = []
    cf = src / "cuts.json"
    if cf.exists():
        cuts = [int(x) for x in json.loads(cf.read_text())]
    diffs: list[float] = [0.0]
    prev = None
    for f in files:
        im = Image.open(f).convert("RGB")
        if prev is not None:
            d = ImageChops.difference(im, prev).convert("L").point(lambda v: 255 if v > 8 else 0)
            n = sum(1 for v in d.getdata() if v)
            diffs.append(n / (im.width * im.height))
        prev = im
    held: list[list[int]] = []
    run0 = -1
    for i, v in enumerate(diffs):
        if i > 0 and v < 0.002:
            if run0 < 0:
                run0 = i
        else:
            if run0 >= 0 and i - run0 >= 12:
                held.append([run0, i - 1])
            run0 = -1
    if run0 >= 0 and len(diffs) - run0 >= 12:
        held.append([run0, len(diffs) - 1])
    pops = [i for i, v in enumerate(diffs) if v > 0.25 and not any(abs(i - c) <= 1 for c in cuts)]
    low = [i for i, v in enumerate(diffs) if 0 < i and v < 0.01]
    rep = {"ticks": len(files), "cuts": cuts, "held_runs": held, "pops": pops, "low_motion_ticks": len(low),
           "diff_per_tick": [round(v, 4) for v in diffs]}
    (out / "audit.json").write_text(json.dumps(rep, indent=1))
    picks = list(range(0, len(files), every))
    w, h = int(640 * scale), int(360 * scale)
    per = 64
    for k in range(0, len(picks), per):
        chunk = picks[k:k + per]
        rows = (len(chunk) + 7) // 8
        sheet = Image.new("RGB", (w * 8, h * rows), (12, 12, 16))
        dr = ImageDraw.Draw(sheet)
        for j, i in enumerate(chunk):
            im = Image.open(files[i]).convert("RGB").resize((w, h), Image.NEAREST)
            x, y = (j % 8) * w, (j // 8) * h
            sheet.paste(im, (x, y))
            mark = "CUT " if i in cuts else ""
            dr.rectangle([x, y, x + 46, y + 11], fill=(0, 0, 0))
            dr.text((x + 2, y), f"{mark}{i}", fill=(255, 255, 0) if mark else (255, 255, 255))
        sheet.save(out / f"sheet_{k // per:02d}.jpg", quality=88)
    print(f"CHASE AUDIT {len(files)} ticks, cuts {cuts}, held runs {held}, pops {pops}, low-motion ticks {len(low)}; sheets in {out}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
