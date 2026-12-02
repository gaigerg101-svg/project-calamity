"""Run 37 lane A: the Snow's band kit (docs/goal37/SNOW_LOOK_RULES.md S1-S3). Pieces come from PixelLab (art/wip/r37a/pl/, one `create_image_pixen` = 1 generation each);
this module snaps them to the game's palette with a per-band haze (the value ladder), pads them, and composes whole strips.
  - grade(): the Dead Cells way (LIGHT_RULES source 4): re-value one picture toward the band's fog in Lab (L, chroma, a/b hue push), then snap every pixel to
    art/palette.json (belltower blues, hollow ice, dream violets, gate/yard rose for the dusk glow, ichor only its dim steps). Alpha stays 0/255.
  - Strip: an RGBA canvas pieces are pasted on (flip_h only, whole pixels).
Nothing is scaled or rotated. Provenance is written by the recipe scripts into art/kit/provenance.json.
"""
from __future__ import annotations

import json
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
PL = ROOT / "art" / "wip" / "r37a" / "pl"
OUT = ROOT / "art" / "arenas" / "snow"

_PAL = json.loads((ROOT / "art" / "palette.json").read_text(encoding="utf-8"))
_EXT = {e["name"]: e["hex"] for e in _PAL["extended"]}
_MAS = {e["name"]: e["hex"] for e in _PAL["master"]}


def hx(h: str) -> np.ndarray:
    h = h.lstrip("#")
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], dtype=np.float32)


# ---- colour space -------------------------------------------------------------------------------------------------------------------------------
_M = np.array([[0.4124564, 0.3575761, 0.1804375], [0.2126729, 0.7151522, 0.0721750], [0.0193339, 0.1191920, 0.9503041]], dtype=np.float32)
_WHITE = np.array([0.95047, 1.0, 1.08883], dtype=np.float32)


def srgb_to_lab(rgb: np.ndarray) -> np.ndarray:
    c = rgb.astype(np.float32) / 255.0
    c = np.where(c > 0.04045, ((c + 0.055) / 1.055) ** 2.4, c / 12.92)
    xyz = (c @ _M.T) / _WHITE
    f = np.where(xyz > 0.008856, np.cbrt(xyz), 7.787 * xyz + 16.0 / 116.0)
    return np.stack([116.0 * f[..., 1] - 16.0, 500.0 * (f[..., 0] - f[..., 1]), 200.0 * (f[..., 1] - f[..., 2])], axis=-1)


def luma(rgb: np.ndarray) -> np.ndarray:
    return 0.299 * rgb[..., 0] + 0.587 * rgb[..., 1] + 0.114 * rgb[..., 2]


# ---- palettes -----------------------------------------------------------------------------------------------------------------------------------
def _names(prefix: str, lo: int, hi: int) -> list[str]:
    return ["%s_%02d" % (prefix, i) for i in range(lo, hi + 1)]


# the snow's body: the belltower blues (a bright step is only for a rim), the hollow ice (teal), the dream violets (the twilight), the dusk's rose + amber
COOL = _names("belltower", 1, 10) + _names("hollow", 2, 8) + _names("dream", 2, 6)
WARM = _names("yard", 4, 9) + _names("gate", 5, 10) + ["belltower_11", "belltower_12", "belltower_13"]
ICHOR_DIM = ["ichor_1", "ichor_2"]
BONE = ["bone_tan"]


def palette(names: list[str]) -> np.ndarray:
    out = []
    for n in names:
        h = _EXT.get(n) or _MAS.get(n)
        if h is None:
            raise KeyError(n)
        out.append(hx(h))
    return np.array(out, dtype=np.float32)


class Pal:
    def __init__(self, names: list[str]):
        self.names = names
        self.rgb = palette(names)
        self.lab = srgb_to_lab(self.rgb)

    def snap(self, rgb: np.ndarray, chunk: int = 200000) -> np.ndarray:
        """Nearest palette colour (Lab distance) per pixel; rgb (...,3) float -> uint8 (...,3)."""
        flat = rgb.reshape(-1, 3)
        lab = srgb_to_lab(np.clip(flat, 0, 255))
        out = np.empty((flat.shape[0], 3), dtype=np.uint8)
        for i in range(0, flat.shape[0], chunk):
            d = ((lab[i:i + chunk, None, :] - self.lab[None, :, :]) ** 2).sum(-1)
            out[i:i + chunk] = self.rgb[d.argmin(1)].astype(np.uint8)
        return out.reshape(rgb.shape)


SKY_NAMES = _names("belltower", 1, 10) + _names("dream", 2, 7) + _names("yard", 4, 9) + _names("gate", 5, 10) + ["belltower_11", "belltower_12", "belltower_13"]
SKY_PAL = Pal(SKY_NAMES)
ICE = _names("hollow", 4, 8)
SNOW_PAL = Pal(_names("belltower", 1, 10) + _names("dream", 3, 6) + ICE + ["gate_09", "gate_10", "belltower_12", "belltower_13", "yard_07", "yard_08"] + ICHOR_DIM + BONE)
BAND_PAL = Pal(_names("belltower", 1, 10) + _names("dream", 3, 6) + ["gate_09"])
COOL_PAL = Pal(COOL)
COOL_ICHOR_PAL = Pal(COOL + ICHOR_DIM)
NIGHT_PAL = Pal(["belltower_01", "belltower_02", "belltower_03", "belltower_04", "belltower_05", "belltower_06", "belltower_07", "belltower_08", "belltower_09",
                 "hollow_02", "hollow_03", "hollow_04", "hollow_05", "hollow_06", "hollow_07", "hollow_08", "hollow_09", "dream_02", "dream_03", "dream_04", "dream_05", "dream_06", "dream_07"])


# ---- grading ------------------------------------------------------------------------------------------------------------------------------------
def load(name: str) -> Image.Image:
    p = PL / (name if name.endswith(".png") else name + ".png")
    return Image.open(p).convert("RGBA")


def grade(im: Image.Image, fog: str = "5e6a90", haze: float = 0.0, lscale: float = 0.62, loff: float = 4.0, chroma: float = 0.8,
          push_ab: tuple[float, float] = (0.0, 0.0), pal: Pal = SNOW_PAL, warm_keep: float = 1.0) -> Image.Image:
    """Re-value a PixelLab piece into the snow's range, then snap to the palette. haze = how far toward the fog (the ladder); lscale/loff squeeze the lightness
    (snow luma <= ~127); chroma scales a/b (calm); push_ab adds a/b (negative b = bluer); warm_keep < 1 pulls warm hues (a>0, b>0) toward the cool axis."""
    a = np.array(im, dtype=np.float32)
    al = a[..., 3] > 127
    rgb = a[..., :3]
    lab = srgb_to_lab(rgb)
    fl = srgb_to_lab(hx(fog)[None, :])[0]
    L = lab[..., 0] * lscale + loff
    A = lab[..., 1] * chroma + push_ab[0]
    B = lab[..., 2] * chroma + push_ab[1]
    if warm_keep < 1.0:
        warm = np.clip((A + B) / 40.0, 0.0, 1.0)  # how warm this pixel is
        k = 1.0 - warm * (1.0 - warm_keep)
        A = A * k
        B = B * k - (1.0 - k) * 8.0
    L = L * (1.0 - haze) + fl[0] * haze
    A = A * (1.0 - haze) + fl[1] * haze
    B = B * (1.0 - haze) + fl[2] * haze
    lab2 = np.stack([L, A, B], axis=-1)
    flat = lab2.reshape(-1, 3)
    out = np.empty((flat.shape[0], 3), dtype=np.uint8)
    for i in range(0, flat.shape[0], 200000):
        d = ((flat[i:i + 200000, None, :] - pal.lab[None, :, :]) ** 2).sum(-1)
        out[i:i + 200000] = pal.rgb[d.argmin(1)].astype(np.uint8)
    res = np.zeros(a.shape, dtype=np.uint8)
    res[..., :3] = out.reshape(rgb.shape)
    res[..., 3] = np.where(al, 255, 0)
    return Image.fromarray(res)


def extend_down(im: Image.Image, h: int, fill: str | None = None, fade_rows: int = 40) -> Image.Image:
    """Pad a piece down to h rows by repeating its last row (kept in palette), so a ridge piece has a body below it; optionally the last fade_rows slide to fill."""
    w, ph = im.size
    if ph >= h:
        return im.crop((0, 0, w, h))
    a = np.array(im)
    last = a[-1:, :, :].copy()
    body = np.repeat(last, h - ph, axis=0)
    # columns whose last row is transparent stay transparent: continue the nearest opaque colour of the row above instead
    for x in range(w):
        if body[0, x, 3] == 0:
            col = a[:, x, 3] > 0
            if col.any():
                y = np.nonzero(col)[0].max()
                body[:, x, :] = a[y, x, :]
    out = np.concatenate([a, body], axis=0)
    if fill is not None:
        f = hx(fill).astype(np.uint8)
        rows = h - ph
        n = min(fade_rows, rows)
        # a hard step (no alpha): the last n rows alternate through a 2-row ordered pattern toward the fill colour
        for i in range(n):
            y = h - n + i
            t = (i + 1) / n
            m = ((np.arange(w) + y) % 2 == 0) if t < 0.5 else np.ones(w, dtype=bool)
            if t >= 0.5 and t < 0.75:
                m = ((np.arange(w) + y) % 4 != 0)
            sel = m & (out[y, :, 3] > 0)
            out[y, sel, :3] = f
    return Image.fromarray(out)


def trim(im: Image.Image) -> Image.Image:
    bb = im.getbbox()
    return im.crop(bb) if bb else im


def skyline(im: Image.Image) -> np.ndarray:
    """First opaque row per column (height if none)."""
    a = np.array(im)[..., 3] > 0
    first = np.where(a.any(0), a.argmax(0), a.shape[0])
    return first


class Strip:
    def __init__(self, w: int, h: int):
        self.im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        self.w, self.h = w, h

    def paste(self, piece: Image.Image, x: int, y: int, flip: bool = False) -> None:
        if flip:
            piece = piece.transpose(Image.FLIP_LEFT_RIGHT)
        self.im.alpha_composite(piece, (x, y)) if (x >= 0 and y >= 0 and x + piece.width <= self.w and y + piece.height <= self.h) else self._clipped(piece, x, y)

    def _clipped(self, piece: Image.Image, x: int, y: int) -> None:
        x0, y0 = max(0, x), max(0, y)
        x1, y1 = min(self.w, x + piece.width), min(self.h, y + piece.height)
        if x1 <= x0 or y1 <= y0:
            return
        sub = piece.crop((x0 - x, y0 - y, x1 - x, y1 - y))
        self.im.alpha_composite(sub, (x0, y0))

    def save(self, path: Path) -> None:
        path.parent.mkdir(parents=True, exist_ok=True)
        a = np.array(self.im)
        a[..., 3] = np.where(a[..., 3] > 127, 255, 0)
        a[a[..., 3] == 0, :3] = 0
        Image.fromarray(a).save(path, optimize=True)


def crossfade_x(a: Image.Image, b: Image.Image, x0: int, x1: int, steps: int = 8) -> Image.Image:
    """Join two same-height opaque pictures a (left) and b (right) in a stepped Bayer dissolve over columns x0..x1 of the result; the result's width is x1-x0+... no:
    a and b are already positioned on a common canvas (same size); the dissolve picks b where an ordered threshold < the column's level."""
    assert a.size == b.size
    w, h = a.size
    bay = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]], dtype=np.float32) / 16.0
    xs = np.arange(w)
    lv = np.clip((xs - x0) / max(1.0, float(x1 - x0)), 0.0, 1.0)
    lv = np.round(lv * steps) / steps
    ys = np.arange(h)
    thr = bay[ys[:, None] % 4, xs[None, :] % 4]
    use_b = thr < lv[None, :]
    aa, bb = np.array(a), np.array(b)
    out = np.where(use_b[..., None], bb, aa)
    return Image.fromarray(out.astype(np.uint8))


def stats(im: Image.Image, name: str = "") -> dict:
    a = np.array(im)
    m = a[..., 3] > 0
    if not m.any():
        return {"name": name, "px": 0}
    l = luma(a[..., :3].astype(np.float32))[m]
    return {"name": name, "px": int(m.sum()), "luma_p50": round(float(np.percentile(l, 50)), 1), "luma_p98": round(float(np.percentile(l, 98)), 1), "luma_max": round(float(l.max()), 1),
            "colours": int(len({tuple(c) for c in a[m][:, :3].reshape(-1, 3)[::17]}))}
