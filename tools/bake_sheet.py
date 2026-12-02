#!/usr/bin/env python3
"""Contact sheets of painted bake frames (night 01, art lane).

  python tools/bake_sheet.py look  OUT.png  dirA/idx dirB/idx ...   one cell per <bake out dir>/<frame index>
  python tools/bake_sheet.py refs  OUT.png  dir/idx                 idle x4 next to the three style refs
  python tools/bake_sheet.py strip OUT.png  dir  [--every 3]        every Nth frame of one bake dir, with sockets

Bake dirs are relative to C:/Users/gaige/calamity-bake/out (for example hair_parted/idle0). Frames are cropped to
the figure so the 64 px cell does not waste the sheet. Scale is always x4 nearest.
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bake_post as bp  # noqa: E402

ROOT = bp.ROOT
BG = (40, 38, 52, 255)


def crop_box(im: Image.Image) -> tuple[int, int, int, int]:
    b = im.getbbox()
    return b if b else (0, 0, im.width, im.height)


def cells(specs: list[str], scale: int, labels: list[str] | None = None, bg=BG) -> Image.Image:
    imgs = []
    for sp in specs:
        d, i = sp.rsplit("/", 1)
        im, _ = bp.paint(d, int(i))
        imgs.append(im)
    # same crop for every cell so figures compare at the same position
    x0 = min(crop_box(i)[0] for i in imgs) - 2
    y0 = min(crop_box(i)[1] for i in imgs) - 2
    x1 = max(crop_box(i)[2] for i in imgs) + 2
    y1 = max(crop_box(i)[3] for i in imgs) + 2
    w, h = (x1 - x0) * scale, (y1 - y0) * scale
    sheet = Image.new("RGBA", (len(imgs) * (w + 6), h + 14), bg)
    d = ImageDraw.Draw(sheet)
    for k, im in enumerate(imgs):
        c = im.crop((x0, y0, x1, y1)).resize((w, h), Image.NEAREST)
        sheet.alpha_composite(c, (k * (w + 6) + 3, 12))
        d.text((k * (w + 6) + 3, 1), (labels[k] if labels else specs[k])[:28], fill=(240, 236, 228, 255))
    return sheet


def heads(specs: list[str], scale: int, half: int = 13) -> Image.Image:
    """Head close-ups: a (2*half)-px square around the head socket of each frame."""
    w = 2 * half * scale
    sheet = Image.new("RGBA", (len(specs) * (w + 6), w + 14), BG)
    d = ImageDraw.Draw(sheet)
    for k, sp in enumerate(specs):
        dd, i = sp.rsplit("/", 1)
        im, _ = bp.paint(dd, int(i))
        sk = json.loads((bp.BAKE / dd / "sockets.json").read_text())["frames"][int(i)]["head"]
        cx, cy = int(round(sk[0])), int(round(sk[1])) - 3
        c = im.crop((cx - half, cy - half, cx + half, cy + half)).resize((w, w), Image.NEAREST)
        sheet.alpha_composite(c, (k * (w + 6) + 3, 12))
        d.text((k * (w + 6) + 3, 1), sp[:26], fill=(240, 236, 228, 255))
    return sheet


def strip(outdir: str, every: int, scale: int = 4) -> Image.Image:
    socks = json.loads((bp.BAKE / outdir / "sockets.json").read_text())
    n = len(socks["frames"])
    idx = list(range(0, n, every))
    cf = socks.get("clip_frames", list(range(n)))
    sheet = cells([f"{outdir}/{i}" for i in idx], scale, [f"c{int(cf[i])} i{i}" for i in idx])
    d = ImageDraw.Draw(sheet)
    return sheet


def anims(stem: str, out: Path, scale: int = 4, names: list[str] | None = None, sockets: bool = True) -> None:
    """Every animation of a packed strip, one row each, with sockets and tick holds (proof sheet)."""
    meta = json.loads((ROOT / f"assets/wip/hero/{stem}.json").read_text(encoding="utf-8"))
    strip = Image.open(ROOT / f"assets/wip/hero/{stem}.png").convert("RGBA")
    cw, ch = meta["cell"]
    names = names or list(meta["anim_index"].keys())
    cols = max(len(meta["anim_index"][n]) for n in names)
    acols = int(meta.get("atlas_cols", len(meta["frame_names"])))

    def cell_img(idx: int) -> Image.Image:
        r, c = divmod(idx, acols)
        return strip.crop((c * cw, r * ch, (c + 1) * cw, (r + 1) * ch))

    # crop rows to the content so nothing is wasted
    ys = [cell_img(i).getbbox() for i in range(len(meta["frame_names"]))]
    y0, y1 = min(b[1] for b in ys if b) - 1, max(b[3] for b in ys if b) + 1
    h = (y1 - y0) * scale
    W = cols * (cw * scale + 4)
    sheet = Image.new("RGBA", (W, len(names) * (h + 14)), BG)
    d = ImageDraw.Draw(sheet)
    cols_sock = {"feet": (60, 220, 90), "hand_r": (255, 80, 80), "hand_l": (255, 160, 60), "weapon_tip": (255, 220, 60), "head": (90, 160, 255)}
    for r, n in enumerate(names):
        top = r * (h + 14)
        hold = meta["animations"][n]["holds"]
        d.text((2, top), f"{n}  {len(hold)} drawings, {sum(hold)} ticks, holds {hold}", fill=(255, 255, 120, 255))
        for k, idx in enumerate(meta["anim_index"][n]):
            cell = cell_img(idx).crop((0, y0, cw, y1)).resize((cw * scale, h), Image.NEAREST)
            x = k * (cw * scale + 4)
            sheet.alpha_composite(cell, (x, top + 14))
            d.line((x, top + 14 + (60 - y0) * scale, x + cw * scale, top + 14 + (60 - y0) * scale), fill=(60, 220, 90, 90))
            if sockets:
                for sn, col in cols_sock.items():
                    px, py = meta["sockets"][f"{n}_{k}"][sn]
                    cx, cy = x + int(px * scale), top + 14 + int((py - y0) * scale)
                    d.rectangle((cx - 1, cy - 1, cx + 1, cy + 1), fill=col + (255,))
            tg = meta["tags"].get(f"{n}_{k}", [])
            if tg:
                d.text((x + 2, top + 14), ",".join(tg), fill=(120, 255, 160, 255))
    out.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out)
    print("wrote", out, sheet.size)


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("mode", choices=["look", "strip", "heads", "anims"])
    ap.add_argument("out")
    ap.add_argument("targets", nargs="+")
    ap.add_argument("--every", type=int, default=3)
    ap.add_argument("--scale", type=int, default=4)
    a = ap.parse_args()
    out = Path(a.out)
    out.parent.mkdir(parents=True, exist_ok=True)
    if a.mode == "anims":
        anims(a.targets[0], out, a.scale, a.targets[1:] or None)
    elif a.mode == "heads":
        heads(a.targets, a.scale).save(out)
    elif a.mode == "look":
        cells(a.targets, a.scale).save(out)
    else:
        strip(a.targets[0], a.every, a.scale).save(out)
    print("wrote", out)
    return 0


if __name__ == "__main__":
    sys.exit(main())
