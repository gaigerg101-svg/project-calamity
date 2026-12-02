"""Run 20 C: the pipeline comparison sheet (same clip, several methods), at 1x and 2x, with measured numbers per row.

python tools/r20/anim_compare.py out.png label=dir:glob ...
Each frame is snapped to art/palette.json and its alpha to 0/255 FIRST (what the game would ship), feet put on one ground line,
then measured: off-palette share before the snap, semi-alpha share, colours used, silhouette jump between frames (IoU).
"""
from __future__ import annotations

import glob
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "rig"))
from rig_bake import palette  # noqa: E402

PAL = palette()


def ship(im: Image.Image) -> tuple[np.ndarray, dict[str, float]]:
    a = np.array(im.convert("RGBA")).astype(np.int32)
    vis = a[..., 3] > 0
    semi = ((a[..., 3] > 0) & (a[..., 3] < 255)).sum() / max(1, vis.sum())
    keep = a[..., 3] >= 128
    rgb = a[..., :3][keep]
    d = ((rgb[:, None, :] - PAL[None, :, :]) ** 2).sum(-1)
    off = (d.min(1) > 0).mean() if len(rgb) else 0.0
    out = np.zeros_like(a)
    out[keep, :3] = PAL[d.argmin(1)]
    out[keep, 3] = 255
    cols = len({tuple(c) for c in out[keep, :3]})
    return out.astype(np.uint8), {"off_palette": float(off), "semi_alpha": float(semi), "colours": cols}


def ground(a: np.ndarray, g: int = 121) -> np.ndarray:
    ys = np.where(a[..., 3] > 0)[0]
    if not len(ys):
        return a
    s = g - int(ys.max())
    s = max(s, -int(ys.min()))
    b = np.roll(a, s, axis=0)
    if s > 0:
        b[:s] = 0
    elif s < 0:
        b[s:] = 0
    return b


def main(argv: list[str]) -> None:
    out = Path(argv[0])
    rows = []
    for spec in argv[1:]:
        lab, pat = spec.split("=", 1)
        files = sorted(glob.glob(pat))
        frames, stats = [], []
        for f in files:
            im = Image.open(f).convert("RGBA")
            if im.size != (192, 160):  # one cell size for every row: 160x128 sources sit at (16, 8) of a 192x160 cell
                pad = Image.new("RGBA", (192, 160), (0, 0, 0, 0))
                pad.alpha_composite(im, (16, 8))
                im = pad
            arr, st = ship(im)
            frames.append(ground(arr, 150))
            stats.append(st)
        ious = []
        for i in range(len(frames)):
            m1 = frames[i][..., 3] > 0
            m2 = frames[(i + 1) % len(frames)][..., 3] > 0
            ious.append((m1 & m2).sum() / max(1, (m1 | m2).sum()))
        info = "off-pal %.0f%%  semi-a %.0f%%  colours %d  IoU min %.2f mean %.2f" % (
            100 * np.mean([s["off_palette"] for s in stats]), 100 * np.mean([s["semi_alpha"] for s in stats]),
            max(s["colours"] for s in stats), min(ious), float(np.mean(ious)))
        rows.append((lab, frames, info))
        print(lab, len(frames), info)
    cw, ch = 192, 160
    cols = max(len(r[1]) for r in rows)
    lab_h = 14
    W = cols * cw * 2 + 20
    H = sum(lab_h + ch + ch * 2 + 8 for _ in rows)
    sheet = Image.new("RGBA", (W, H), (38, 36, 54, 255))
    d = ImageDraw.Draw(sheet)
    y = 0
    for lab, frames, info in rows:
        d.text((4, y + 1), f"{lab}   ({info})", fill=(235, 235, 235, 255))
        y += lab_h
        for c, fr in enumerate(frames):  # 1x strip
            sheet.alpha_composite(Image.fromarray(fr), (10 + c * cw, y))
        y += ch
        for c, fr in enumerate(frames):  # 2x strip
            im = Image.fromarray(fr).resize((cw * 2, ch * 2), Image.NEAREST)
            sheet.alpha_composite(im, (10 + c * cw * 2, y))
            d.line([(10 + c * cw * 2, y + 150 * 2 + 1), (10 + (c + 1) * cw * 2 - 4, y + 150 * 2 + 1)], fill=(70, 66, 92, 255))
        y += ch * 2 + 8
    out.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out)
    print(out, sheet.size)


if __name__ == "__main__":
    main(sys.argv[1:])
