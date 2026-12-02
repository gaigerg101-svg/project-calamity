"""Run 45 lane M: the clip kit. One enemy's redone clips are made in four steps, each a function here:
  1. source: cut one drawing out of the shipped sheet and pad it onto a bigger cell (`source_png`)
  2. author: a rig (parts on pivots, polygons read off `gridview.py`) + per-frame curves; `bake()` = tools/rig/rig_bake.py (RotSprite, palette snap, joint outline close)
  3. dress: pixel overlays on the baked frames (`Frame` helpers: smear streaks, a crimson seam glow, dirt clods, ice chips) in palette colours, alpha 0 / 255
  4. ship: `write_extra_sheet()` writes `<enemy>_r45.png` + the clip table that goes into the enemy's sheet json under "extra" (EnemyArt reads it), plus the 3x contact
     sheet, the colour-removed silhouette sheet and an animatic gif (`proofs/r45/m/<enemy>/`)
Timing is data: a clip carries "holds" (relative weights); the enemy's tell_f / active_f / recover_f in its data json stretches them (IchorEnemy._frame_index).
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "rig"))
import rig_bake  # noqa: E402

PAL = rig_bake.palette()
INK = (0x0b, 0x09, 0x12)
SNAP_PAL = PAL


def use_source_colours(src_png: Path) -> None:
    """A shipped enemy sheet is not on the global palette (its own ramp): snap to the global palette PLUS the source drawing's own colours, so the untouched pixels stay exact."""
    global SNAP_PAL
    a = np.array(Image.open(src_png).convert("RGBA"))
    sc = a[a[..., 3] > 0][:, :3].astype(np.int32)
    SNAP_PAL = np.unique(np.concatenate([PAL, sc]), axis=0)


def snap(im: Image.Image) -> Image.Image:
    """Alpha to 0 / 255 and every pixel to the nearest allowed colour (the global palette + the source drawing's own colours)."""
    a = np.array(im.convert("RGBA"))
    op = a[..., 3] > 127
    a[..., 3] = np.where(op, 255, 0)
    rgb = a[..., :3].reshape(-1, 3).astype(np.int32)
    d = ((rgb[:, None, :] - SNAP_PAL[None, :, :]) ** 2).sum(-1)
    a[..., :3] = SNAP_PAL[d.argmin(1)].reshape(a.shape[0], a.shape[1], 3).astype(np.uint8)
    a[~op] = 0
    return Image.fromarray(a)


def source_png(sheet: Path, cell: tuple[int, int], row: int, col: int, new_cell: tuple[int, int], offset: tuple[int, int], out: Path) -> Path:
    """The drawing at (row, col) of `sheet`, placed at `offset` on a transparent `new_cell` canvas; returns the path (relative to the repo, as rig_bake wants)."""
    im = Image.open(sheet).convert("RGBA").crop((col * cell[0], row * cell[1], (col + 1) * cell[0], (row + 1) * cell[1]))
    can = Image.new("RGBA", new_cell, (0, 0, 0, 0))
    can.alpha_composite(im, offset)
    out.parent.mkdir(parents=True, exist_ok=True)
    can.save(out)
    return out


def bake(rig: dict, out_dir: Path) -> list[Image.Image]:
    """Bakes the rig's frames (rig_bake.bake) and returns them as images (also saved as rig_NN.png in out_dir)."""
    paths = rig_bake.bake(rig, out_dir)
    return [Image.open(p).convert("RGBA") for p in paths]


class Frame:
    """A baked frame with pixel-overlay helpers (everything whole pixels, palette colours, alpha 255)."""

    def __init__(self, im: Image.Image):
        self.im = im.convert("RGBA").copy()
        self.px = self.im.load()

    def put(self, x: int, y: int, col: tuple[int, int, int], under: bool = False) -> None:
        if 0 <= x < self.im.width and 0 <= y < self.im.height:
            if under and self.px[x, y][3] > 0:
                return
            self.px[x, y] = (col[0], col[1], col[2], 255)

    def line(self, x0: int, y0: int, x1: int, y1: int, col: tuple[int, int, int], under: bool = False) -> None:
        n = max(abs(x1 - x0), abs(y1 - y0), 1)
        for i in range(n + 1):
            self.put(round(x0 + (x1 - x0) * i / n), round(y0 + (y1 - y0) * i / n), col, under)

    def rect(self, x: int, y: int, w: int, h: int, col: tuple[int, int, int], under: bool = False) -> None:
        for yy in range(y, y + h):
            for xx in range(x, x + w):
                self.put(xx, yy, col, under)

    def recolour(self, box: tuple[int, int, int, int], fn) -> None:
        """fn(r, g, b) -> (r, g, b) or None, over the opaque pixels in box (x0, y0, x1, y1 exclusive)."""
        for y in range(box[1], box[3]):
            for x in range(box[0], box[2]):
                if 0 <= x < self.im.width and 0 <= y < self.im.height and self.px[x, y][3] > 0:
                    r = fn(*self.px[x, y][:3])
                    if r is not None:
                        self.px[x, y] = (r[0], r[1], r[2], 255)

    def done(self) -> Image.Image:
        return snap(self.im)


def silhouette(im: Image.Image, col=(20, 20, 28)) -> Image.Image:
    m = im.convert("RGBA").getchannel("A").point(lambda v: 255 if v > 127 else 0)
    out = Image.new("RGBA", im.size, (0, 0, 0, 0))
    out.paste(Image.new("RGBA", im.size, col + (255,)), (0, 0), m)
    return out


def diff_pct(a: Image.Image, b: Image.Image) -> float:
    pa, pb = a.load(), b.load()
    n = tot = 0
    for y in range(a.height):
        for x in range(a.width):
            ca, cb = pa[x, y], pb[x, y]
            if ca[3] > 127 or cb[3] > 127:
                tot += 1
                n += ca != cb
    return 100.0 * n / tot if tot else 0.0


def contact_sheet(clips: dict[str, list[Image.Image]], out_png: Path, out_sil: Path | None = None, scale: int = 3, hero_h: int = 48, holds: dict[str, list[int]] | None = None) -> None:
    """3x rows of frames (one clip a row) on a dark backdrop, with the frame number and its hold in ticks; and the same sheet with the colour removed.
    A 48 px bar on the left of the first row is the hero's height."""
    cw = max(f.width for fr in clips.values() for f in fr)
    ch = max(f.height for fr in clips.values() for f in fr)
    cols = max(len(fr) for fr in clips.values())
    lab = 74
    W, H = lab + cols * cw * scale, len(clips) * ch * scale
    sheet = Image.new("RGBA", (W, H), (38, 36, 54, 255))
    sil = Image.new("RGBA", (W, H), (205, 205, 215, 255))
    d1, d2 = ImageDraw.Draw(sheet), ImageDraw.Draw(sil)
    for r, (name, frs) in enumerate(clips.items()):
        y0 = r * ch * scale
        d1.text((4, y0 + 4), f"{name} {len(frs)}", fill=(230, 230, 230, 255))
        d2.text((4, y0 + 4), name, fill=(30, 30, 30, 255))
        if r == 0:
            d1.rectangle([4, y0 + ch * scale - hero_h * scale, 14, y0 + ch * scale - 1], outline=(110, 150, 230, 255))
            d1.text((16, y0 + ch * scale - 12), "48", fill=(110, 150, 230, 255))
        for k, f in enumerate(frs):
            x0 = lab + k * cw * scale
            big = f.resize((f.width * scale, f.height * scale), Image.NEAREST)
            for dd, bg in ((d1, (60, 58, 80, 255)), (d2, (170, 170, 180, 255))):
                dd.rectangle([x0, y0, x0 + cw * scale - 1, y0 + ch * scale - 1], outline=bg)
            sheet.alpha_composite(big, (x0, y0))
            sil.alpha_composite(silhouette(f).resize((f.width * scale, f.height * scale), Image.NEAREST), (x0, y0))
            hold = f" x{holds[name][k]}" if holds and name in holds and k < len(holds[name]) else ""
            d1.text((x0 + 3, y0 + ch * scale - 12), f"{k}{hold}", fill=(150, 150, 170, 255))
    out_png.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out_png)
    if out_sil is not None:
        sil.save(out_sil)


def animatic_gif(clips: list[tuple[list[Image.Image], list[int]]], out: Path, scale: int = 3) -> None:
    """One gif of the clips in order; each frame shown for its hold in ticks (1 tick = 1000/60 ms, rounded to 10 ms)."""
    frames: list[Image.Image] = []
    durs: list[int] = []
    for frs, holds in clips:
        for f, h in zip(frs, holds):
            bg = Image.new("RGBA", f.size, (38, 36, 54, 255))
            bg.alpha_composite(f)
            frames.append(bg.resize((f.width * scale, f.height * scale), Image.NEAREST).convert("P", palette=Image.ADAPTIVE))
            durs.append(max(20, int(round(h * 1000 / 60 / 10)) * 10))
    out.parent.mkdir(parents=True, exist_ok=True)
    frames[0].save(out, save_all=True, append_images=frames[1:], duration=durs, loop=0)


def write_extra_sheet(png_out: Path, clips: dict[str, list[Image.Image]], cell: tuple[int, int], anchor: tuple[int, int], meta: dict[str, dict]) -> dict:
    """Writes one row per clip into `png_out` (cells of `cell`) and returns the "extra" entry for the enemy's sheet json:
    {"png": name, "cell": [w, h], "anchor": [x, y], "clips": {name: {"row", "frames", "fps", "loop", "holds": [...]}}}.
    `meta[name]` = {"holds": [weights per drawing], "loop": bool}. The frames are snapped (alpha 0 / 255, palette)."""
    cw, ch = cell
    cols = max(len(f) for f in clips.values())
    sheet = Image.new("RGBA", (cols * cw, len(clips) * ch), (0, 0, 0, 0))
    table: dict[str, dict] = {}
    for r, (name, frs) in enumerate(clips.items()):
        for k, f in enumerate(frs):
            assert f.size == cell, (name, k, f.size, cell)
            sheet.alpha_composite(snap(f), (k * cw, r * ch))
        m = meta.get(name, {})
        table[name] = {"row": r, "frames": len(frs), "fps": int(m.get("fps", 10)), "loop": bool(m.get("loop", False)), "holds": list(m.get("holds", [6] * len(frs)))}
        for extra_key in ("raw", "loop_from"):  # raw: the holds are ticks, not weights (a long state loops its tail from drawing loop_from)
            if extra_key in m:
                table[name][extra_key] = m[extra_key]
    png_out.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(png_out)
    return {"png": png_out.name, "cell": [cw, ch], "anchor": list(anchor), "clips": table}


def merge_extra(sheet_json: Path, entry: dict) -> None:
    """Puts the "extra" entry (replacing an earlier one with the same png) into an enemy's sheet json; the shipped clips are untouched."""
    d = json.loads(sheet_json.read_text(encoding="utf-8"))
    ex = [e for e in d.get("extra", []) if e.get("png") != entry["png"]]
    ex.append(entry)
    d["extra"] = ex
    sheet_json.write_text(json.dumps(d, indent=1), encoding="utf-8", newline="\n")
