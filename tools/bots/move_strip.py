#!/usr/bin/env python3
"""Run 16 lane A: a 12 fps strip of one boss move from a capture's kept frames (tools/capture.py --keep-frames --no-gif).

  python tools/bots/move_strip.py --frames proofs/r16/a/lunge_frames --from 60 --to 180 --out proofs/r16/a/lunge_strip --crop 60,150,520,170 --stamp abc1234

Writes <out>_12fps_1x.png (every 5th frame side by side in rows, at 1x: what the critic and the lead judge) and
<out>_3x_NN.png (the same frames, 4 to a sheet, at 3x nearest: what the builder looks at, frame by frame). Each frame is
labelled with its tick. No video is written.
"""
from __future__ import annotations

import argparse
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--frames", required=True)
    ap.add_argument("--from", dest="start", type=int, default=0)
    ap.add_argument("--to", dest="end", type=int, default=0)
    ap.add_argument("--step", type=int, default=5, help="5 = 12 fps")
    ap.add_argument("--crop", default="0,0,640,360", help="x,y,w,h in game px")
    ap.add_argument("--out", required=True)
    ap.add_argument("--stamp", default="")
    ap.add_argument("--cols", type=int, default=3)
    ap.add_argument("--tick0", type=int, default=0, help="the frame number of the move's tick 0 (labels show move ticks)")
    ap.add_argument("--per", type=int, default=4, help="frames on one 3x sheet")
    ap.add_argument("--bigcols", type=int, default=1, help="columns on a 3x sheet")
    ap.add_argument("--log", default="", help="the capture's Bridge log: with --move, the frame range is found from it")
    ap.add_argument("--move", default="", help="comma list of move ids (Desire.move in the log): the strip runs from the first one's start to the last one's end")
    ap.add_argument("--follow", action="store_true", help="centre the crop on the middle of Desire and the hero each frame (a wide room, a moving camera)")
    a = ap.parse_args()
    rows = []
    if a.log:
        import json
        rows = json.load(open(ROOT / a.log))["rows"]
    if rows and a.move:
        want = a.move.split(",")
        hit = [i for i, r in enumerate(rows) if str(r.get("Desire", {}).get("move", "")) in want]
        if not hit:
            raise SystemExit(f"no rows with move {a.move}")
        a.start, a.end, a.tick0 = hit[0], hit[-1] + 1, hit[0]
        print(f"{a.move}: frames {a.start}-{a.end}")
    files = sorted((ROOT / a.frames).glob("f*.png"))
    if not files:
        raise SystemExit("no frames")
    first = int(files[0].stem[1:])
    x, y, w, h = (int(v) for v in a.crop.split(","))
    picks: list[tuple[int, Image.Image]] = []
    for n in range(a.start, a.end + 1, a.step):
        p = files[0].with_name(f"f{first + n:08d}.png")
        if not p.exists():
            break
        cx0 = x
        if a.follow and rows and n < len(rows):
            r = rows[n]
            cam_left = float(r.get("Camera", {}).get("x", 320.0)) - 320.0
            mid = (float(r.get("Desire", {}).get("x", 0.0)) + float(r.get("Hero", {}).get("x", 0.0))) * 0.5 - cam_left
            cx0 = int(max(0, min(640 - w, mid - w / 2)))
        picks.append((n, Image.open(p).convert("RGB").crop((cx0, y, cx0 + w, y + h))))
    out = ROOT / a.out
    out.parent.mkdir(parents=True, exist_ok=True)
    rows = (len(picks) + a.cols - 1) // a.cols
    sheet = Image.new("RGB", (a.cols * (w + 2), rows * (h + 12) + 12), (12, 12, 16))
    d = ImageDraw.Draw(sheet)
    for i, (n, im) in enumerate(picks):
        cx, cy = (i % a.cols) * (w + 2), (i // a.cols) * (h + 12)
        sheet.paste(im, (cx, cy + 10))
        d.text((cx + 2, cy), f"t{n - a.tick0}", fill=(200, 200, 210))
    d.text((2, sheet.height - 11), f"12 fps, 1x, commit {a.stamp}", fill=(150, 150, 160))
    one = out.with_name(out.name + "_12fps_1x.png")
    sheet.save(one)
    print(one.relative_to(ROOT), len(picks), "frames")
    per = a.per
    bc = a.bigcols
    for s in range(0, len(picks), per):
        chunk = picks[s:s + per]
        rws = (len(chunk) + bc - 1) // bc
        big = Image.new("RGB", (w * 3 * bc + 4 * (bc - 1), rws * (h * 3 + 14)), (12, 12, 16))
        bd = ImageDraw.Draw(big)
        for j, (n, im) in enumerate(chunk):
            bx, by = (j % bc) * (w * 3 + 4), (j // bc) * (h * 3 + 14)
            big.paste(im.resize((w * 3, h * 3), Image.NEAREST), (bx, by + 14))
            bd.text((bx + 4, by + 1), f"tick {n - a.tick0} (frame {n})  commit {a.stamp}", fill=(220, 220, 230))
        bp = out.with_name(f"{out.name}_3x_{s // per:02d}.png")
        big.save(bp)
        print(bp.relative_to(ROOT))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
