#!/usr/bin/env python3
"""Run 16 lane B: the look-at-every-frame sheets of one move, from the sheet the game loads (assets/bosses/desire_r15/).

  python -I tools/r16b/move_sheet.py <tag> <clip> [<clip> ...] [--box x,y,w,h --from T --to T]

Writes proofs/r16b/<tag>/ (every file name carries the commit hash):
  <hash>_<clip>_contact_3x.png   every drawing of the clip in order, 3x, with its name and ticks, the floor line and the anchor
  <hash>_strip12_2x.png          the clips played end to end, one tile every 5 ticks (12 fps), 2x: what the critic judges
--box draws the contract's hitbox (px from the anchor, facing right, y up negative) on the tiles whose tick is inside --from..--to
(ticks counted from the first clip's first tick).
"""
from __future__ import annotations

import json
import subprocess
import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
D = ROOT / "assets" / "bosses" / "desire_r15"
BG = (26, 21, 38, 255)
PER_ROW = 5


def main() -> int:
    args = sys.argv[1:]
    box = None
    t_from = t_to = -1
    if "--box" in args:
        i = args.index("--box")
        box = [int(v) for v in args[i + 1].split(",")]
        t_from, t_to = int(args[args.index("--from") + 1]), int(args[args.index("--to") + 1])
        args = args[:i]
    tag, clips = args[0], args[1:]
    h = subprocess.run(["git", "rev-parse", "--short=8", "HEAD"], cwd=ROOT, capture_output=True, text=True).stdout.strip()
    dirty = subprocess.run(["git", "status", "--porcelain", "--", "assets/bosses/desire_r15"], cwd=ROOT, capture_output=True, text=True).stdout.strip()
    if dirty:
        h += "-dirty"
    m = json.loads((D / "desire.json").read_text())
    sheet = Image.open(D / "desire.png").convert("RGBA")
    cw, ch = m["cell"]
    ax, ay = m["anchor"]
    out_dir = ROOT / "proofs" / "r16b" / tag
    out_dir.mkdir(parents=True, exist_ok=True)

    def cell(f: int) -> Image.Image:
        fr = m["frames"][f]["frame"]
        t = Image.new("RGBA", (cw, ch), BG)
        t.alpha_composite(sheet.crop((fr["x"], fr["y"], fr["x"] + cw, fr["y"] + ch)))
        d = ImageDraw.Draw(t)
        d.line((0, ay + 1, cw, ay + 1), fill=(74, 65, 102, 255))
        d.line((ax, ay + 1, ax, ay + 4), fill=(255, 201, 52, 255))
        return t

    def with_box(t: Image.Image) -> Image.Image:
        if box:
            ImageDraw.Draw(t).rectangle((ax + box[0], ay + box[1], ax + box[0] + box[2] - 1, ay + box[1] + box[3] - 1), outline=(224, 49, 74, 255))
        return t

    timeline: list[tuple[str, int]] = []
    for name in clips:
        t2f = m["animations"][name]["tick_to_frame"]
        base = len(timeline)
        timeline += [(name, f) for f in t2f]
        runs: list[list[int]] = []
        for k, f in enumerate(t2f):
            if runs and runs[-1][0] == f:
                runs[-1][2] += 1
            else:
                runs.append([f, k, 1])
        rows = (len(runs) + PER_ROW - 1) // PER_ROW
        out = Image.new("RGBA", (PER_ROW * cw * 3, rows * (ch * 3 + 14) + 14), BG)
        d = ImageDraw.Draw(out)
        for i, (f, k0, n) in enumerate(runs):
            t = cell(f)
            if box and any(t_from <= base + k < t_to for k in range(k0, k0 + n)):
                t = with_box(t)
            x, y = (i % PER_ROW) * cw * 3, (i // PER_ROW) * (ch * 3 + 14)
            out.alpha_composite(t.resize((cw * 3, ch * 3), Image.NEAREST), (x, y))
            d.text((x + 4, y + ch * 3 + 1), f"{m['frame_names'][f]}  ticks {k0}-{k0 + n - 1} (x{n})", fill=(255, 201, 52))
        d.text((4, out.height - 12), f"{h}  {name}: {len(runs)} drawings in {len(t2f)} ticks, 3x", fill=(181, 180, 208))
        out.convert("RGB").save(out_dir / f"{h}_{name}_contact_3x.png")
        print(name, len(t2f), "ticks", len(runs), "drawings", "longest hold", max(r[2] for r in runs))
    # every drawing of the move in play order on one sheet, 2x (session 2: 33 clips; one image a move is looked at whole, the 3x sheets are for the detail)
    runs_all: list[list] = []
    for k, (name, f) in enumerate(timeline):
        if runs_all and runs_all[-1][0] == f and runs_all[-1][1] == name:
            runs_all[-1][3] += 1
        else:
            runs_all.append([f, name, k, 1])
    per8 = 8
    rows8 = (len(runs_all) + per8 - 1) // per8
    alls = Image.new("RGBA", (per8 * cw * 2, rows8 * (ch * 2 + 14) + 14), BG)
    da = ImageDraw.Draw(alls)
    for i, (f, name, k0, n) in enumerate(runs_all):
        t = cell(f)
        if box and any(t_from <= k < t_to for k in range(k0, k0 + n)):
            t = with_box(t)
        x, y = (i % per8) * cw * 2, (i // per8) * (ch * 2 + 14)
        alls.alpha_composite(t.resize((cw * 2, ch * 2), Image.NEAREST), (x, y))
        da.text((x + 4, y + ch * 2 + 1), f"{name} t{k0} x{n} {m['frame_names'][f][:22]}", fill=(255, 201, 52))
    da.text((4, alls.height - 12), f"{h}  {' + '.join(clips)}: every drawing in play order, 2x", fill=(181, 180, 208))
    alls.convert("RGB").save(out_dir / f"{h}_all_2x.png")
    ticks = list(range(0, len(timeline), 5))
    per = 10
    rows = (len(ticks) + per - 1) // per
    strip = Image.new("RGBA", (per * cw * 2, rows * (ch * 2 + 14) + 14), BG)
    d = ImageDraw.Draw(strip)
    for i, t in enumerate(ticks):
        name, f = timeline[t]
        c = cell(f)
        if box and t_from <= t < t_to:
            c = with_box(c)
        x, y = (i % per) * cw * 2, (i // per) * (ch * 2 + 14)
        strip.alpha_composite(c.resize((cw * 2, ch * 2), Image.NEAREST), (x, y))
        d.text((x + 4, y + ch * 2 + 1), f"tick {t}  {name}", fill=(255, 201, 52))
    d.text((4, strip.height - 12), f"{h}  {' + '.join(clips)}: one tile every 5 ticks (12 fps), 2x, drawn in place (the game moves the body)", fill=(181, 180, 208))
    strip.convert("RGB").save(out_dir / f"{h}_strip12_2x.png")
    print("wrote", out_dir, h)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
