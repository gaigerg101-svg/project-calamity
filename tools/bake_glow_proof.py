#!/usr/bin/env python3
"""Stills and GIFs for the glow proofs (night 01 block F), from `tools/capture.py --keep-frames` runs.

  python tools/bake_glow_proof.py awakened   proofs/n1/glow_awakened   normal_frames + awakened_frames of the same idle tape
  python tools/bake_glow_proof.py kindled    proofs/n1/glow_kindled    kindled_combo_frames + kindled_combo_log.json
Writes still_x4.png (x5 / x4 crops, nearest) and a side-by-side GIF. Crops are whole-number nearest scales, nothing smoothed.
"""
from __future__ import annotations

import glob
import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
BG = (30, 28, 40)


def frames(d: Path) -> list[Path]:
    return [Path(p) for p in sorted(glob.glob(str(d / "f*.png")))]


def crop(p: Path, box: tuple[int, int, int, int], scale: int) -> Image.Image:
    im = Image.open(p).convert("RGB").crop(box)
    return im.resize((im.width * scale, im.height * scale), Image.NEAREST)


def label(im: Image.Image, text: str) -> Image.Image:
    out = Image.new("RGB", (im.width, im.height + 14), BG)
    out.paste(im, (0, 14))
    ImageDraw.Draw(out).text((3, 1), text, fill=(240, 236, 228))
    return out


def save_gif(path: Path, ims: list[Image.Image], fps: int) -> None:
    pal_src = Image.new("RGB", (ims[0].width, ims[0].height * min(6, len(ims))))
    step = max(1, len(ims) // 6)
    for k, i in enumerate(ims[::step][:6]):
        pal_src.paste(i, (0, k * ims[0].height))
    pal = pal_src.quantize(colors=255, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
    q = [i.quantize(palette=pal, dither=Image.Dither.NONE) for i in ims]
    q[0].save(path, save_all=True, append_images=q[1:], duration=int(1000 / fps), loop=0, disposal=1)


def awakened(folder: Path) -> None:
    n = frames(folder / "normal_frames")
    a = frames(folder / "awakened_frames")
    count = min(len(n), len(a))
    hero = (170, 200, 230, 275)  # the hero stands at about x 200 in the lab; head near y 217
    head = (186, 202, 216, 232)
    picks = [20, 126, 140, 200, 262]  # shine rows near the top of the streak, mid shine, no shine, late shine
    picks = [p for p in picks if p < count]
    cols = []
    for p in picks:
        t = label(crop(n[p], hero, 4), f"normal t={p / 60:.2f}s")
        w = label(crop(a[p], hero, 4), f"awakened t={p / 60:.2f}s")
        th = label(crop(n[p], head, 8), "normal head x8")
        wh = label(crop(a[p], head, 8), "awakened head x8")
        col = Image.new("RGB", (max(t.width, th.width), t.height + w.height + th.height + wh.height + 12), BG)
        y = 0
        for im in (t, w, th, wh):
            col.paste(im, (0, y))
            y += im.height + 4
        cols.append(col)
    sheet = Image.new("RGB", (sum(c.width for c in cols) + 6 * len(cols), max(c.height for c in cols)), BG)
    x = 0
    for c in cols:
        sheet.paste(c, (x, 0))
        x += c.width + 6
    sheet.save(folder / "still_x4.png")
    gif = []
    for i in range(0, count, 2):
        l = label(crop(n[i], hero, 4), "normal")
        r = label(crop(a[i], hero, 4), "awakened")
        s = Image.new("RGB", (l.width + r.width + 6, l.height), BG)
        s.paste(l, (0, 0))
        s.paste(r, (l.width + 6, 0))
        gif.append(s)
    save_gif(folder / "normal_vs_awakened.gif", gif, 30)
    print("awakened:", folder / "still_x4.png", len(gif), "gif frames")


def kindled(folder: Path) -> None:
    fr = frames(folder / "kindled_combo_frames")
    log = json.loads((folder / "kindled_combo_log.json").read_text(encoding="utf-8"))["rows"]
    box = (150, 240, 262, 326)
    seen: dict[tuple[str, int], int] = {}
    for i, r in enumerate(log):
        v = r.get("Visual", {})
        key = (str(v.get("anim")), int(v.get("frame", -1)))
        if v.get("weapon") and key[0] == "slash_1":
            seen.setdefault(key, i)
    want = [("slash_1", 1), ("slash_1", 2), ("slash_1", 3), ("slash_1", 4), ("slash_1", 5)]
    picks = [(k, seen[k]) for k in want if k in seen]
    ims = [label(crop(fr[i], box, 4), f"slash_1 drawing {k[1]} (tick {i}) tier 2") for k, i in picks]
    sheet = Image.new("RGB", (sum(i.width for i in ims) + 6 * len(ims), max(i.height for i in ims)), BG)
    x = 0
    for im in ims:
        sheet.paste(im, (x, 0))
        x += im.width + 6
    sheet.save(folder / "still_x4.png")
    # the gold line alone: a x8 close-up of the blade at the contact drawing, across the pulse steps
    contact = seen.get(("slash_1", 4))
    if contact is not None:
        close = (170, 270, 230, 320)
        strip = [label(crop(fr[contact + k], close, 6), f"+{k} ticks") for k in range(0, 12, 3) if contact + k < len(fr)]
        s2 = Image.new("RGB", (sum(i.width for i in strip) + 6 * len(strip), max(i.height for i in strip)), BG)
        x = 0
        for im in strip:
            s2.paste(im, (x, 0))
            x += im.width + 6
        s2.save(folder / "blade_closeup_x6.png")
    print("kindled:", folder / "still_x4.png", [i for _k, i in picks])


def main() -> int:
    mode, folder = sys.argv[1], ROOT / sys.argv[2]
    {"awakened": awakened, "kindled": kindled}[mode](folder)
    return 0


if __name__ == "__main__":
    sys.exit(main())
