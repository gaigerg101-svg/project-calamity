"""Run 46 lane A: the deterministic cleanup every generated drawing goes through (the method, step 4), and the strip packer.

  * alpha to 0/255 (>= 128 kept);
  * colours snapped to the APPROVED BODY's own palette: body_e0 snapped to art/palette.json gives the ramp set (so every frame of every
    clip shares the body's colours, and every colour is in art/palette.json: the meter's off-palette check is 0);
  * isolated specks dropped (an opaque pixel with < 2 opaque 8-neighbours) and pinholes filled (a clear pixel with >= 7);
  * a 1 px outline: every silhouette edge pixel (opaque with a clear 4-neighbour) takes the outline colour of the body (its darkest
    ramp colour), the way the approved drawing is outlined;
  * aligned on a body anchor: a frame the rig says stands on the floor gets its lowest opaque row put on the ground line (no hop);
    frames in the air stay where the rig drew them (the code carries the arc).

  python tools/r46a/clean.py <frames dir or glob> <out.png> [--ground=<row>] [--planted=0,1,2]
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
BODY = ROOT / "assets/bosses/rimefang_r45/src/body_e0_pad256x176.png"
GROUND_ROW = 146
GOLD = {(0xFF, 0xC9, 0x34), (0xFF, 0xF0, 0x8A)}  # the parry's gold: never on the body  # the approved body's lowest opaque row on the 256x176 canvas (its paws)


def palette_json() -> np.ndarray:
    pj = json.loads((ROOT / "art" / "palette.json").read_text(encoding="utf-8"))
    cols: list[tuple[int, int, int]] = []

    def walk(o: object) -> None:
        if isinstance(o, str) and o.startswith("#") and len(o) in (7, 9):
            cols.append((int(o[1:3], 16), int(o[3:5], 16), int(o[5:7], 16)))
        elif isinstance(o, dict):
            for v in o.values():
                walk(v)
        elif isinstance(o, list):
            for v in o:
                walk(v)

    walk(pj)
    return np.array(sorted(set(cols)), dtype=np.int32)


def _nearest(rgb: np.ndarray, pal: np.ndarray) -> np.ndarray:
    # weighted RGB (redmean-ish): keeps the warm crack ramp from sliding to grey
    r = (rgb[:, None, 0] + pal[None, :, 0]) / 2.0
    d = (2 + r / 256) * (rgb[:, None, 0] - pal[None, :, 0]) ** 2 + 4 * (rgb[:, None, 1] - pal[None, :, 1]) ** 2 + (2 + (255 - r) / 256) * (rgb[:, None, 2] - pal[None, :, 2]) ** 2
    return d.argmin(1)


_BODY_PAL: np.ndarray | None = None


def body_palette() -> np.ndarray:
    """The approved body snapped to art/palette.json: the colours every Rimefang drawing may use."""
    global _BODY_PAL
    if _BODY_PAL is None:
        a = np.array(Image.open(BODY).convert("RGBA")).astype(np.int32)
        rgb = a[..., :3][a[..., 3] >= 128]
        pj = palette_json()
        pj = np.array([c for c in pj.tolist() if tuple(c) not in GOLD], dtype=np.int32)
        idx = _nearest(rgb, pj)
        # gold (#ffc934 / #fff08a) is the parry's colour only (GG): the body's orange cracks snap to the nearest non-gold ramp colour
        cols = {tuple(int(v) for v in pj[i]) for i in idx} - GOLD
        _BODY_PAL = np.array(sorted(cols), dtype=np.int32)
    return _BODY_PAL


def outline_colour(pal: np.ndarray) -> np.ndarray:
    lum = pal[:, 0] * 0.299 + pal[:, 1] * 0.587 + pal[:, 2] * 0.114
    return pal[int(lum.argmin())]


def _neigh8(m: np.ndarray) -> np.ndarray:
    p = np.pad(m.astype(np.int32), 1)
    h, w = m.shape
    return sum(p[1 + dy:1 + dy + h, 1 + dx:1 + dx + w] for dy in (-1, 0, 1) for dx in (-1, 0, 1) if dy or dx)


def clean(im: Image.Image, pal: np.ndarray | None = None, outline: bool = True) -> np.ndarray:
    pal = body_palette() if pal is None else pal
    a = np.array(im.convert("RGBA")).astype(np.int32)
    keep = a[..., 3] >= 128
    # specks and pinholes
    n = _neigh8(keep)
    keep = (keep & (n >= 2)) | (~keep & (n >= 7))
    out = np.zeros_like(a)
    rgb = a[..., :3].copy()
    # a filled pinhole takes its neighbours' mean colour
    if (keep & (a[..., 3] < 128)).any():
        ys, xs = np.where(keep & (a[..., 3] < 128))
        for y, x in zip(ys, xs):
            y0, y1, x0, x1 = max(0, y - 1), y + 2, max(0, x - 1), x + 2
            m = a[y0:y1, x0:x1, 3] >= 128
            if m.any():
                rgb[y, x] = a[y0:y1, x0:x1, :3][m].mean(0)
    sel = rgb[keep]
    if len(sel):
        out[keep, :3] = pal[_nearest(sel, pal)]
    out[keep, 3] = 255
    if outline:
        p = np.pad(keep, 1)
        h, w = keep.shape
        clear4 = ~p[0:h, 1:w + 1] | ~p[2:h + 2, 1:w + 1] | ~p[1:h + 1, 0:w] | ~p[1:h + 1, 2:w + 2]
        edge = keep & clear4
        out[edge, :3] = outline_colour(pal)
    return out.astype(np.uint8)


def outline_pass(a: np.ndarray, pal: np.ndarray | None = None) -> np.ndarray:
    """Re-draw the 1 px outline after pixels were removed (desmear, debris): every silhouette edge pixel takes the outline colour."""
    pal = body_palette() if pal is None else pal
    keep = a[..., 3] > 0
    p = np.pad(keep, 1)
    h, w = keep.shape
    clear4 = ~p[0:h, 1:w + 1] | ~p[2:h + 2, 1:w + 1] | ~p[1:h + 1, 0:w] | ~p[1:h + 1, 2:w + 2]
    out = a.copy()
    out[keep & clear4, :3] = outline_colour(pal)
    return out


def to_ground(a: np.ndarray, ground: int = GROUND_ROW) -> np.ndarray:
    ys = np.where(a[..., 3] > 0)[0]
    if not len(ys):
        return a
    s = ground - int(ys.max())
    s = max(s, -int(ys.min()))
    b = np.roll(a, s, axis=0)
    if s > 0:
        b[:s] = 0
    elif s < 0:
        b[s:] = 0
    return b


def pack(frames: list[np.ndarray], out_png: Path) -> None:
    h, w = frames[0].shape[:2]
    strip = np.zeros((h, w * len(frames), 4), np.uint8)
    for i, f in enumerate(frames):
        strip[:, i * w:(i + 1) * w] = f
    out_png.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray(strip).save(out_png)


def sheet3x(frames: list[np.ndarray], out: Path, cols: int = 8, labels: list[str] | None = None, bg=(38, 46, 74)) -> None:
    from PIL import ImageDraw
    h, w = frames[0].shape[:2]
    rows = (len(frames) + cols - 1) // cols
    sh = Image.new("RGBA", (cols * w * 3, rows * (h * 3 + 14)), bg + (255,))
    d = ImageDraw.Draw(sh)
    for i, f in enumerate(frames):
        im = Image.fromarray(f).resize((w * 3, h * 3), Image.NEAREST)
        x, y = (i % cols) * w * 3, (i // cols) * (h * 3 + 14)
        sh.alpha_composite(im, (x, y + 14))
        d.text((x + 4, y + 1), labels[i] if labels else str(i), fill=(255, 255, 255, 255))
    out.parent.mkdir(parents=True, exist_ok=True)
    sh.convert("RGB").save(out)


if __name__ == "__main__":
    src = Path(sys.argv[1])
    files = sorted(src.glob("f*.png"), key=lambda p: int(p.stem[1:])) if src.is_dir() else [Path(x) for x in sys.argv[1].split(",")]
    opts = dict(a[2:].split("=", 1) for a in sys.argv[3:] if a.startswith("--"))
    planted = {int(x) for x in opts.get("planted", "").split(",") if x}
    fr = [clean(Image.open(f)) for f in files]
    fr = [to_ground(f, int(opts.get("ground", GROUND_ROW))) if i in planted else f for i, f in enumerate(fr)]
    pack(fr, Path(sys.argv[2]))
    print(len(fr), "frames ->", sys.argv[2], "palette", len(body_palette()))
