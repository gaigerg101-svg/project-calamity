#!/usr/bin/env python3
"""Cut one move's own clip out of a kept-frames capture (night 01 art lane, review round 2).

  python tools/bake_proof_cut.py <frames_dir> <log.json> <out_dir> <anim> [--pad 6] [--box x0,y0,x1,y1]
Finds the physics ticks whose Bridge Visual row shows <anim>, adds --pad ticks each side, and writes into <out_dir>:
clip.mp4 (x3 nearest, 60 fps), clip.gif (x3 crop), clip_filmstrip.png (every 2nd frame, x3 crop), clip_log.json (the log slice).
Whole-number nearest scales only; nothing is smoothed.
"""
from __future__ import annotations

import argparse
import glob
import json
import subprocess
from pathlib import Path

from PIL import Image, ImageDraw

BG = (30, 28, 40)


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("frames")
    ap.add_argument("log")
    ap.add_argument("out")
    ap.add_argument("anim")
    ap.add_argument("--pad", type=int, default=6)
    ap.add_argument("--box", default="120,200,300,326")
    a = ap.parse_args()
    frames = sorted(glob.glob(str(Path(a.frames) / "f*.png")))
    rows = json.loads(Path(a.log).read_text(encoding="utf-8"))["rows"]
    hits = [i for i, r in enumerate(rows) if r.get("Visual", {}).get("anim") == a.anim]
    if not hits:
        raise SystemExit(f"no Visual rows for {a.anim}")
    lo, hi = max(0, hits[0] - a.pad), min(len(frames) - 1, hits[-1] + a.pad)
    out = Path(a.out)
    out.mkdir(parents=True, exist_ok=True)
    box = tuple(int(v) for v in a.box.split(","))
    ims = [Image.open(frames[i]).convert("RGB") for i in range(lo, hi + 1)]
    crops = [im.crop(box).resize(((box[2] - box[0]) * 3, (box[3] - box[1]) * 3), Image.NEAREST) for im in ims]
    pal_src = Image.new("RGB", (crops[0].width, crops[0].height * min(6, len(crops))))
    step = max(1, len(crops) // 6)
    for k, c in enumerate(crops[::step][:6]):
        pal_src.paste(c, (0, k * crops[0].height))
    pal = pal_src.quantize(colors=255, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
    q = [c.quantize(palette=pal, dither=Image.Dither.NONE) for c in crops]
    q[0].save(out / "clip.gif", save_all=True, append_images=q[1:], duration=int(1000 / 30), loop=0, disposal=1)  # every 2nd frame below
    pick = list(range(0, len(crops), 2))[:12]
    w, h = crops[0].size
    sheet = Image.new("RGB", (w * len(pick), h + 14), BG)
    d = ImageDraw.Draw(sheet)
    for n, k in enumerate(pick):
        sheet.paste(crops[k], (n * w, 14))
        v = rows[lo + k].get("Visual", {})
        d.text((n * w + 3, 1), f"tick {lo + k} {v.get('anim')}:{v.get('frame')}", fill=(240, 236, 228))
    sheet.save(out / "clip_filmstrip.png")
    first = Path(frames[lo]).stem[1:]  # f00000012 -> 00000012
    subprocess.run(["ffmpeg", "-y", "-hide_banner", "-loglevel", "error", "-framerate", "60", "-start_number", str(int(first)),
                    "-i", str(Path(a.frames) / "f%08d.png"), "-frames:v", str(hi - lo + 1),
                    "-vf", "scale=iw*3:ih*3:flags=neighbor", "-pix_fmt", "yuv420p", str(out / "clip.mp4")], check=True)
    (out / "clip_log.json").write_text(json.dumps({"slice": [lo, hi], "anim": a.anim, "rows": rows[lo:hi + 1]}), encoding="utf-8", newline="\n")
    print(f"{a.anim}: ticks {lo}..{hi} -> {out}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
