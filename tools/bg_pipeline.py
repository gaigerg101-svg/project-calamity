#!/usr/bin/env python3
"""bg_pipeline: painted/AI background -> native-pixel, palette-true layer (kickoff 8.4).

Convert one layer:
    python tools/bg_pipeline.py <src.png> --preset far --biome belltower --area belltower --name towers_far
        [--levels 5] [--factor N] [--target-h 360] [--dither|--no-dither]

Re-run everything listed in a manifest:
    python tools/bg_pipeline.py batch assets/wip/bg/batch.json

Compose a parallax still (layers back to front, each  path@parallax,anchor,dy ):
    python tools/bg_pipeline.py compose --out proofs/p2_bg/composite_yard.png --cam-x 200 \
        --layer a/sky.png@0.05,top,0 --layer a/far.png@0.2,bottom,-10

Pipeline (in this order):
  1. whole-number downscale to native size (crop a few px so the size divides; never a fractional resample)
  2. magenta key / source alpha -> alpha 0 (cut-out layers), 1-2 px fringe eaten
  3. grayscale value map (luma), percentile stretch
  4. quantize to N value levels
  5. 3x3 mode filter ("despeckle") removes noise pixels
  6. ordered Bayer dither, ONLY where the value map is a large smooth gradient (sky preset)
  7. gradient map through biomes.<biome> of art/palette.json (evenly spaced steps for N levels)
  8. pixel_lint on the result: clean -> assets/approved/bg/<area>/<name>.png, else assets/wip/bg/<area>/
     and a before/after proof in proofs/p2_bg/.
The mode filter runs before the dither so the Bayer pattern is not flattened; the dither mask makes the
result identical to "dither only across smooth gradients".
"""
from __future__ import annotations

import argparse
import json
import math
import sys
import warnings
from dataclasses import dataclass, replace
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

TOOLS = Path(__file__).resolve().parent
ROOT = TOOLS.parent
sys.path.insert(0, str(TOOLS))

import pixel_lint  # noqa: E402

# ---------------------------------------------------------------------------
# presets
# ---------------------------------------------------------------------------


@dataclass(frozen=True)
class Preset:
    levels: int                # number of value levels
    ramp: tuple[float, float]  # which part of the biome ramp the levels span (0 = darkest, 1 = brightest)
    target_h: int = 360        # native height the factor aims for
    reduce: str = "mean"       # block reduction: mean | median
    dither: bool = False
    dither_strength: float = 1.0
    smooth_thr: float = 0.03   # value-gradient per px under which a pixel counts as "smooth"
    mode_passes: int = 1
    mode_full: bool = False    # True: real 3x3 mode; False: only replace pixels with < 2 same-level neighbours
    stretch: tuple[float, float] = (1.0, 99.0)
    gamma: float = 1.0
    equalize: float = 0.0      # 0..1 blend towards histogram equalisation (spreads tones over all levels)
    local: float = 0.0         # 0..1 local-contrast boost (high-pass of the value map)
    fringe: int = 1            # px at source resolution eaten from the magenta edge
    warm_split: bool | None = None  # None = auto (on for cool biomes with a warm tail: belltower, hollow)
    warm_thr: float = 0.06     # (R-B)/255 above which a native pixel counts as warm light


PRESETS: dict[str, Preset] = {
    # big smooth gradients, clouds: few levels, dither only the large smooth zones
    "sky": Preset(levels=6, ramp=(0.05, 0.92), dither=True, mode_passes=2, mode_full=True, smooth_thr=0.018, equalize=0.4),
    # distant landmark: 4-6 levels, atmospheric (compressed ramp), chunky shapes
    "far": Preset(levels=5, ramp=(0.10, 0.88), mode_passes=1, mode_full=True, fringe=2, equalize=0.6),
    # mid city/cliff: 8-10 levels
    "mid": Preset(levels=8, ramp=(0.04, 0.92), reduce="mean", mode_passes=1, mode_full=True, local=0.15, equalize=0.5),
    # near structure: 8-10 levels, full ramp
    "near": Preset(levels=9, ramp=(0.0, 0.90), reduce="mean", mode_passes=1, mode_full=True, local=0.20, equalize=0.5),
    # foreground silhouettes: dark, low detail
    "fg": Preset(levels=5, ramp=(0.0, 0.48), reduce="median", mode_passes=1, mode_full=True, fringe=2, equalize=0.35),
}


# ---------------------------------------------------------------------------
# palette
# ---------------------------------------------------------------------------


def load_biome(biome: str, palette_path: Path | None = None) -> np.ndarray:
    pal = json.loads(Path(palette_path or ROOT / "art" / "palette.json").read_text(encoding="utf-8"))
    if biome not in pal["biomes"]:
        raise SystemExit(f"unknown biome '{biome}', have: {', '.join(pal['biomes'])}")
    return np.array([[int(h[i:i + 2], 16) for i in (1, 3, 5)] for h in pal["biomes"][biome]], dtype=np.uint8)


# ---------------------------------------------------------------------------
# steps
# ---------------------------------------------------------------------------


def pick_factor(h: int, w: int, target_h: int) -> int:
    """Whole-number downscale factor that lands the height closest to target_h."""
    return max(1, int(round(h / float(target_h))))


def crop_to_multiple(arr: np.ndarray, f: int) -> np.ndarray:
    """Crop (centred) so both sides divide by f. Never resamples."""
    h, w = arr.shape[:2]
    dh, dw = h % f, w % f
    top, left = dh // 2, dw // 2
    return arr[top:h - (dh - top), left:w - (dw - left)]


def magenta_mask(rgb: np.ndarray, tol: float = 110.0) -> np.ndarray:
    d = np.sqrt((rgb[..., 0] - 255.0) ** 2 + rgb[..., 1] ** 2 + (rgb[..., 2] - 255.0) ** 2)
    return d < tol


def dilate(mask: np.ndarray, r: int) -> np.ndarray:
    out = mask.copy()
    for _ in range(r):
        p = np.pad(out, 1, mode="edge")
        out = (p[1:-1, 1:-1] | p[:-2, 1:-1] | p[2:, 1:-1] | p[1:-1, :-2] | p[1:-1, 2:])
    return out


def load_source(path: Path, keep_alpha: bool = True) -> tuple[np.ndarray, np.ndarray, bool]:
    """Returns rgb float32 HxWx3, opaque-weight float32 HxW (1 = real art), had_cutout."""
    im = Image.open(path)
    has_alpha = im.mode in ("RGBA", "LA", "PA") or "transparency" in im.info
    rgba = np.array(im.convert("RGBA"), dtype=np.float32)
    rgb, a = rgba[..., :3], rgba[..., 3] / 255.0
    key = magenta_mask(rgb)
    if has_alpha and keep_alpha and (a < 0.999).any():
        opaque = (a >= 0.5) & ~key
        cut = True
    else:
        opaque = ~key
        cut = bool(key.mean() > 0.002)
    return rgb, opaque.astype(np.float32), cut


def block_sum(a: np.ndarray, f: int) -> np.ndarray:
    h, w = a.shape[:2]
    return a.reshape(h // f, f, w // f, f, *a.shape[2:]).sum(axis=(1, 3))


def luma_of(rgb: np.ndarray) -> np.ndarray:
    return (0.299 * rgb[..., 0] + 0.587 * rgb[..., 1] + 0.114 * rgb[..., 2]) / 255.0


def downscale_value(rgb: np.ndarray, opaque: np.ndarray, f: int, reduce: str, fringe: int
                    ) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    """Whole-number reduction of (luma, alpha). Colour is never averaged with magenta: only trusted pixels vote."""
    if fringe > 0:
        trusted = ~dilate(opaque < 0.5, fringe) & (opaque > 0.5)
    else:
        trusted = opaque > 0.5
    w = trusted.astype(np.float32)
    luma = luma_of(rgb)
    cnt = block_sum(w, f)
    alpha_cov = block_sum((opaque > 0.5).astype(np.float32), f) / float(f * f)
    alpha = alpha_cov >= 0.5
    if reduce == "median":
        h, wd = luma.shape
        blocks = luma.reshape(h // f, f, wd // f, f).transpose(0, 2, 1, 3).reshape(h // f, wd // f, f * f).copy()
        tr = trusted.reshape(h // f, f, wd // f, f).transpose(0, 2, 1, 3).reshape(h // f, wd // f, f * f)
        blocks[~tr] = np.nan
        with np.errstate(all="ignore"), warnings.catch_warnings():
            warnings.simplefilter("ignore", RuntimeWarning)
            v = np.nanmedian(blocks, axis=2)
        fallback = block_sum(luma * w, f) / np.maximum(cnt, 1)
        v = np.where(np.isnan(v), fallback, v)
    else:
        v = block_sum(luma * w, f) / np.maximum(cnt, 1)
    alpha = alpha & (cnt > 0)
    warmth = block_sum(((rgb[..., 0] - rgb[..., 2]) / 255.0) * w, f) / np.maximum(cnt, 1)
    return v.astype(np.float32), alpha, warmth.astype(np.float32)


def gauss(a: np.ndarray, sigma: float) -> np.ndarray:
    r = max(1, int(sigma * 3))
    k = np.exp(-(np.arange(-r, r + 1) ** 2) / (2 * sigma * sigma))
    k /= k.sum()
    out = np.zeros_like(a, dtype=np.float32)
    p = np.pad(a, ((r, r), (0, 0)), mode="edge")
    for i, kv in enumerate(k):
        out += kv * p[i:i + a.shape[0]]
    p = np.pad(out, ((0, 0), (r, r)), mode="edge")
    out2 = np.zeros_like(out)
    for i, kv in enumerate(k):
        out2 += kv * p[:, i:i + a.shape[1]]
    return out2


def value_map(v: np.ndarray, alpha: np.ndarray, p: Preset) -> np.ndarray:
    """Stretch to 0..1 over the opaque pixels, gamma, optional local-contrast boost."""
    px = v[alpha] if alpha.any() else v.ravel()
    lo, hi = np.percentile(px, p.stretch)
    if hi - lo < 1e-4:
        hi = lo + 1e-4
    out = np.clip((v - lo) / (hi - lo), 0, 1)
    if p.equalize > 0 and alpha.any():
        srt = np.sort(out[alpha])
        cdf = np.searchsorted(srt, out, side="left") / float(len(srt))
        out = ((1 - p.equalize) * out + p.equalize * np.clip(cdf, 0, 1)).astype(np.float32)
    if p.local > 0:
        fill = np.where(alpha, out, out[alpha].mean() if alpha.any() else 0.5)
        sigma = max(6.0, min(out.shape) / 14.0)
        low = gauss(fill.astype(np.float32), sigma)
        out = np.clip(out + p.local * (out - low), 0, 1)
    if p.gamma != 1.0:
        out = out ** p.gamma
    return out.astype(np.float32)


def quantize(v: np.ndarray, n: int) -> np.ndarray:
    return np.clip(np.floor(v * n), 0, n - 1).astype(np.int16)


BAYER8 = (np.array([
    [0, 32, 8, 40, 2, 34, 10, 42], [48, 16, 56, 24, 50, 18, 58, 26],
    [12, 44, 4, 36, 14, 46, 6, 38], [60, 28, 52, 20, 62, 30, 54, 22],
    [3, 35, 11, 43, 1, 33, 9, 41], [51, 19, 59, 27, 49, 17, 57, 25],
    [15, 47, 7, 39, 13, 45, 5, 37], [63, 31, 55, 23, 61, 29, 53, 21]], dtype=np.float32) + 0.5) / 64.0 - 0.5


def bayer_quantize(v: np.ndarray, n: int, strength: float) -> np.ndarray:
    h, w = v.shape
    tile = np.tile(BAYER8, (h // 8 + 1, w // 8 + 1))[:h, :w]
    return quantize(np.clip(v + strength * tile / n, 0, 1), n)


def smooth_mask(v: np.ndarray, thr: float) -> np.ndarray:
    """True where the value map is a large smooth gradient (low gradient magnitude on a blurred copy)."""
    s = gauss(v, 1.6)
    gy, gx = np.gradient(s)
    mag = np.sqrt(gx * gx + gy * gy)
    # a pixel is "smooth" only if its whole neighbourhood is smooth, so dither never touches an edge
    m = mag < thr
    return ~dilate(~m, 2)


def mode_filter(q: np.ndarray, alpha: np.ndarray, n: int, passes: int, full: bool) -> np.ndarray:
    """3x3 mode filter over the level map. Only opaque pixels vote and change.
    full=False only touches pixels with fewer than 2 same-level 8-neighbours (noise), so thin lines survive."""
    q = q.copy()
    h, w = q.shape
    for _ in range(passes):
        counts = np.zeros((n, h, w), dtype=np.int16)
        for lvl in range(n):
            m = ((q == lvl) & alpha).astype(np.int16)
            p = np.pad(m, 1)
            c = np.zeros((h, w), dtype=np.int16)
            for dy in (0, 1, 2):
                for dx in (0, 1, 2):
                    c += p[dy:dy + h, dx:dx + w]
            counts[lvl] = c
        own = np.take_along_axis(counts, q[None].astype(np.int64), axis=0)[0]  # includes self
        score = counts.astype(np.float32)
        np.put_along_axis(score, q[None].astype(np.int64), np.take_along_axis(score, q[None].astype(np.int64), axis=0) + 0.5, axis=0)
        best = score.argmax(axis=0).astype(np.int16)
        change = alpha & (best != q)
        if not full:
            change &= own <= 2  # self + at most 1 same-level neighbour
        q = np.where(change, best, q)
    return q


def despeckle_alpha(alpha: np.ndarray) -> np.ndarray:
    """Remove opaque pixels with < 2 opaque 8-neighbours, fill transparent pixels with >= 7."""
    for _ in range(2):
        p = np.pad(alpha.astype(np.int16), 1)
        h, w = alpha.shape
        n = np.zeros((h, w), dtype=np.int16)
        for dy in (0, 1, 2):
            for dx in (0, 1, 2):
                if dy != 1 or dx != 1:
                    n += p[dy:dy + h, dx:dx + w]
        alpha = (alpha & (n >= 2)) | (~alpha & (n >= 7))
    return alpha


def majority(mask: np.ndarray) -> np.ndarray:
    """3x3 majority vote on a boolean map (removes isolated flips)."""
    p = np.pad(mask.astype(np.int16), 1, mode="edge")
    h, w = mask.shape
    n = np.zeros((h, w), dtype=np.int16)
    for dy in (0, 1, 2):
        for dx in (0, 1, 2):
            n += p[dy:dy + h, dx:dx + w]
    return n >= 5


def cool_cap_index(ramp: np.ndarray) -> int | None:
    """Index of the last cool step before the ramp turns warm (R-B > ~10), or None if it never turns warm / is warm throughout."""
    rb = ramp[:, 0].astype(int) - ramp[:, 2].astype(int)
    last = len(ramp) - 1
    for i in range(last // 3, last + 1):
        if rb[i] > 10:
            return i - 1 if i - 1 > 0 else None
    return None


BIOME_AUTO_SPLIT = {"belltower", "hollow"}


def gradient_map(q: np.ndarray, n: int, ramp: np.ndarray, rng: tuple[float, float],
                 warm: np.ndarray | None = None, cool_cap: int | None = None) -> np.ndarray:
    """Level -> ramp colour. With warm + cool_cap, cool-hued pixels (blue-white lightning, moonlit stone) can never
    reach the warm tail of the ramp (bronze, gold); only warm-hued light (windows, embers, rim light) does."""
    last = len(ramp) - 1
    lo, hi = rng[0] * last, rng[1] * last
    idx_w = np.round(np.linspace(lo, hi, n)).astype(int)
    if warm is None or cool_cap is None:
        return ramp[idx_w][q]
    idx_c = np.round(np.linspace(lo, min(hi, cool_cap), n)).astype(int)
    return np.where(warm[..., None], ramp[idx_w][q], ramp[idx_c][q])


# ---------------------------------------------------------------------------
# conversion
# ---------------------------------------------------------------------------


@dataclass
class Convert:
    image: Image.Image           # RGBA native result
    factor: int
    levels: int
    native: tuple[int, int]
    cropped: tuple[int, int]
    cut: bool
    trim: tuple[int, int, int, int] = (0, 0, 0, 0)  # native px removed: left, top, right, bottom


def trim_alpha(out: np.ndarray, mode: str) -> tuple[np.ndarray, tuple[int, int, int, int]]:
    if mode == "none" or not (out[..., 3] > 0).any():
        return out, (0, 0, 0, 0)
    rows = np.flatnonzero((out[..., 3] > 0).any(axis=1))
    cols = np.flatnonzero((out[..., 3] > 0).any(axis=0))
    t, b = int(rows.min()), int(rows.max()) + 1
    l, r = (int(cols.min()), int(cols.max()) + 1) if mode == "both" else (0, out.shape[1])
    return out[t:b, l:r], (l, t, out.shape[1] - r, out.shape[0] - b)


def pad_reflect(out: np.ndarray, to: tuple[int, int]) -> np.ndarray:
    """Grow a layer to at least `to` (w, h; 0 = keep) by mirroring its edge pixels, so a whole-number factor that
    leaves a source slightly under-size still fills a 640x360 screen. Native pixels only, no resampling."""
    h, w = out.shape[:2]
    pw, ph = max(0, to[0] - w) if to[0] else 0, max(0, to[1] - h) if to[1] else 0
    if not (pw or ph):
        return out
    return np.pad(out, ((ph // 2, ph - ph // 2), (pw // 2, pw - pw // 2), (0, 0)), mode="reflect")


def convert(src: Path, preset: Preset, biome: str, factor: int | None = None, palette_path: Path | None = None,
            trim: str | None = None, pad_to: tuple[int, int] | None = None) -> Convert:
    rgb, opaque, cut = load_source(src)
    h0, w0 = rgb.shape[:2]
    f = factor or pick_factor(h0, w0, preset.target_h)
    rgb = crop_to_multiple(rgb, f)
    opaque = crop_to_multiple(opaque, f)
    v, alpha, warmth = downscale_value(rgb, opaque, f, preset.reduce, preset.fringe)
    alpha = despeckle_alpha(alpha) if cut else np.ones_like(alpha, dtype=bool)
    vm = value_map(v, alpha, preset)
    q = quantize(vm, preset.levels)
    q = mode_filter(q, alpha, preset.levels, preset.mode_passes, preset.mode_full)
    if preset.dither:
        qd = bayer_quantize(vm, preset.levels, preset.dither_strength)
        m = smooth_mask(vm, preset.smooth_thr) & alpha & (np.abs(qd - q) <= 1)
        q = np.where(m, qd, q)
    ramp = load_biome(biome, palette_path)
    split = preset.warm_split if preset.warm_split is not None else (biome in BIOME_AUTO_SPLIT)
    warm = majority(warmth > preset.warm_thr) if split else None
    out_rgb = gradient_map(q, preset.levels, ramp, preset.ramp, warm, cool_cap_index(ramp) if split else None)
    out = np.zeros(q.shape + (4,), dtype=np.uint8)
    out[..., :3] = out_rgb
    out[..., 3] = np.where(alpha, 255, 0)
    out[~alpha, :3] = 0
    if trim is None:
        trim = "v" if cut else "none"
    out, tr = trim_alpha(out, trim)
    if pad_to:
        out = pad_reflect(out, pad_to)
    return Convert(Image.fromarray(np.ascontiguousarray(out), "RGBA"), f, preset.levels, (out.shape[1], out.shape[0]), (rgb.shape[1], rgb.shape[0]), cut, tr)


# ---------------------------------------------------------------------------
# proofs
# ---------------------------------------------------------------------------


def _font(size: int):
    for p in ("C:/Windows/Fonts/consola.ttf", "C:/Windows/Fonts/arial.ttf"):
        try:
            return ImageFont.truetype(p, size)
        except OSError:
            continue
    return ImageFont.load_default(size)


def checker(w: int, h: int, cell: int = 8) -> Image.Image:
    yy, xx = np.mgrid[0:h, 0:w]
    m = ((yy // cell + xx // cell) % 2).astype(np.uint8)
    arr = np.where(m[..., None] == 0, np.array([46, 44, 56], np.uint8), np.array([58, 56, 70], np.uint8))
    return Image.fromarray(arr.astype(np.uint8), "RGB")


def over_checker(im: Image.Image) -> Image.Image:
    bg = checker(*im.size).convert("RGBA")
    bg.alpha_composite(im)
    return bg.convert("RGB")


def whole_number_scale(w: int, max_w: int = 1500) -> int:
    for s in (3, 2, 1):
        if w * s <= max_w:
            return s
    return 1


def write_proof(src: Path, res: Convert, out: Path, title: str, status: str, notes: str) -> None:
    s = whole_number_scale(res.native[0])
    big = res.image.resize((res.native[0] * s, res.native[1] * s), Image.NEAREST)
    after = over_checker(big)
    before_src = Image.open(src).convert("RGBA")
    bg = Image.new("RGBA", before_src.size, (255, 0, 255, 255))
    bg.alpha_composite(before_src)
    before = bg.convert("RGB").resize(after.size, Image.LANCZOS)  # a preview of the source only
    pad, head = 10, 34
    sheet = Image.new("RGB", (after.width + pad * 2, head + 12 + before.height + 12 + after.height + pad * 4 + 40), (20, 18, 28))
    d = ImageDraw.Draw(sheet)
    d.text((pad, 8), title, font=_font(16), fill=(240, 236, 224))
    d.text((pad + 4, head - 2), "SOURCE (preview, not to scale)", font=_font(11), fill=(255, 201, 52))
    sheet.paste(before, (pad, head + 12))
    y2 = head + 12 + before.height + pad
    d.text((pad + 4, y2 - 2), f"NATIVE RESULT x{s} nearest   [{status}]", font=_font(11), fill=(255, 201, 52))
    sheet.paste(after, (pad, y2 + 12))
    d.text((pad, y2 + 12 + after.height + 8), notes, font=_font(12), fill=(170, 166, 200))
    sheet = sheet.crop((0, 0, sheet.width, y2 + 12 + after.height + 30))
    out.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out)


# ---------------------------------------------------------------------------
# compose
# ---------------------------------------------------------------------------


def _hex(h: str) -> tuple[int, int, int]:
    return int(h[1:3], 16), int(h[3:5], 16), int(h[5:7], 16)


def hero_marker(master: list[str] | None = None) -> Image.Image:
    """16x48 stand-in for scale (NOT art): ink outline, dusk cloth, skin head, ichor sword hint."""
    ink, dusk, skin, cloth = (0x0b, 0x09, 0x12), (0x2e, 0x27, 0x42), (0xc0, 0x7a, 0x62), (0x4a, 0x41, 0x66)
    im = Image.new("RGBA", (16, 48), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rectangle([4, 0, 11, 9], fill=ink + (255,))
    d.rectangle([5, 1, 10, 8], fill=skin + (255,))
    d.rectangle([2, 10, 13, 33], fill=ink + (255,))
    d.rectangle([3, 11, 12, 32], fill=cloth + (255,))
    d.rectangle([3, 24, 12, 26], fill=dusk + (255,))
    d.rectangle([3, 34, 12, 47], fill=ink + (255,))
    d.rectangle([4, 34, 11, 46], fill=dusk + (255,))
    return im


def compose(items: list[str], cam_x: int, out: Path, view: tuple[int, int] = (640, 360), bg: str = "#0d1024") -> Image.Image:
    """Compose a still. items are applied back to front:
      layer:path@parallax,anchor(top|center|bottom),dy   scrolling layer, tiled if narrower than the view
      sprite:path@x,y                                     bottom-left of the sprite at screen (x, y)
      ground:y,#hex                                       flat ground fill from y down
      hero:x,y                                            16x48 scale stand-in, feet at (x, y)"""
    vw, vh = view
    canvas = Image.new("RGBA", view, _hex(bg) + (255,))
    for item in items:
        kind, _, rest = item.partition(":")
        if kind == "ground":
            gy, _, col = rest.partition(",")
            ImageDraw.Draw(canvas).rectangle([0, int(gy), vw, vh], fill=_hex(col) + (255,))
        elif kind == "hero":
            hx, hy = (int(v) for v in rest.split(","))
            canvas.alpha_composite(hero_marker(), (hx - 8, hy - 48))
        elif kind == "sprite":
            path, _, opt = rest.partition("@")
            bits = opt.split(",")
            x, y = int(bits[0]), int(bits[1])
            im = Image.open(path).convert("RGBA")
            _paste(canvas, im, x, y - im.height)
        elif kind == "layer":
            path, _, opt = rest.partition("@")
            bits = (opt or "1.0").split(",")
            par = float(bits[0])
            anchor = bits[1] if len(bits) > 1 else "bottom"
            dy = int(bits[2]) if len(bits) > 2 else 0
            im = Image.open(path).convert("RGBA")
            x = int(round(cam_x * par))
            if im.width < vw:
                reps = (vw + im.width - 1) // im.width + 1
                wide = Image.new("RGBA", (im.width * reps, im.height))
                for i in range(reps):
                    wide.paste(im, (i * im.width, 0))
                x = x % im.width
                crop = wide.crop((x, 0, x + vw, im.height))
            else:
                x = max(0, min(im.width - vw, x))
                crop = im.crop((x, 0, x + vw, im.height))
            y = dy if anchor == "top" else (vh - crop.height) // 2 + dy if anchor == "center" else vh - crop.height + dy
            _paste(canvas, crop, 0, y)
        else:
            raise SystemExit(f"unknown compose item '{item}'")
    res = canvas.convert("RGB")
    out.parent.mkdir(parents=True, exist_ok=True)
    res.save(out)
    res.resize((vw * 3, vh * 3), Image.NEAREST).save(out.with_name(out.stem + "_x3.png"))
    return res


def _paste(canvas: Image.Image, im: Image.Image, x: int, y: int) -> None:
    """alpha_composite with clipping on every side."""
    l, t = max(0, -x), max(0, -y)
    r, b = min(im.width, canvas.width - x), min(im.height, canvas.height - y)
    if r > l and b > t:
        canvas.alpha_composite(im.crop((l, t, r, b)), (x + l, y + t))


# ---------------------------------------------------------------------------
# CLI
# ---------------------------------------------------------------------------


def run_convert(a: argparse.Namespace) -> int:
    preset = PRESETS[a.preset]
    over = {}
    if a.levels:
        over["levels"] = a.levels
    if a.dither is not None:
        over["dither"] = a.dither
    if a.warm_split is not None:
        over["warm_split"] = a.warm_split
    if a.mode_full is not None:
        over["mode_full"] = a.mode_full
    for k in ("reduce", "gamma", "local", "mode_passes", "fringe", "smooth_thr", "equalize", "warm_thr"):
        v = getattr(a, k)
        if v is not None:
            over[k] = v
    if a.target_h:
        over["target_h"] = a.target_h
    if a.ramp:
        over["ramp"] = (a.ramp[0], a.ramp[1])
    preset = replace(preset, **over)
    biome = a.biome or a.area
    src = Path(a.src)
    res = convert(src, preset, biome, a.factor, trim=a.trim, pad_to=tuple(a.pad_to) if a.pad_to else None)
    wip_dir = ROOT / "assets" / "wip" / "bg" / a.area
    app_dir = ROOT / "assets" / "approved" / "bg" / a.area
    wip_dir.mkdir(parents=True, exist_ok=True)
    wip_path = wip_dir / f"{a.name}.png"
    res.image.save(wip_path)
    side = {
        "biome": biome, "preset": a.preset, "source": src.as_posix(), "factor": res.factor,
        "levels": preset.levels, "native_size": list(res.native), "cropped_source": list(res.cropped),
        "cutout": res.cut, "trimmed_native_px_ltrb": list(res.trim), "padded_to": a.pad_to,
    }
    wip_path.with_suffix(".json").write_text(json.dumps(side, indent=1) + "\n", encoding="utf-8")
    lint = pixel_lint.lint_file(wip_path, pixel_lint.Config())
    if lint.status == "fail":
        status = "WIP (lint failed)"
        for p in lint.problems:
            print(f"LINT FAIL [{p.check}] {p.message}")
        final = wip_path
    else:
        app_dir.mkdir(parents=True, exist_ok=True)
        final = app_dir / f"{a.name}.png"
        res.image.save(final)
        final.with_suffix(".json").write_text(json.dumps(side, indent=1) + "\n", encoding="utf-8")
        wip_path.unlink()
        wip_path.with_suffix(".json").unlink()
        status = "APPROVED (lint clean)"
    used = len({tuple(p[:3]) for p in np.array(res.image).reshape(-1, 4) if p[3]})
    notes = (f"src {Image.open(src).size[0]}x{Image.open(src).size[1]} -> factor 1/{res.factor} -> native {res.native[0]}x{res.native[1]}"
             f" | preset {a.preset} levels {preset.levels} reduce {preset.reduce} dither {preset.dither} | biome {biome} | {used} colours")
    proof = ROOT / "proofs" / "p2_bg" / f"{a.area}_{a.name}.png"
    write_proof(src, res, proof, f"{a.area}/{a.name}", status, notes)
    print(f"{status}: {final.relative_to(ROOT).as_posix()}  native {res.native[0]}x{res.native[1]} factor {res.factor} colours {used}")
    print(f"proof: {proof.relative_to(ROOT).as_posix()}")
    return 0 if lint.status != "fail" else 1


def run_compose(a: argparse.Namespace) -> int:
    compose(a.item, a.cam_x, Path(a.out), bg=a.bg)
    print(f"composite: {a.out} (+ _x3)")
    return 0


def run_batch(manifest: Path) -> int:
    """Re-run every conversion + composite listed in a manifest (assets/wip/bg/batch.json). Paths are relative to the repo root.
    conversions: [{src, preset, biome, area, name, args: ["--factor", "2", ...]}]; composites: [{out, cam_x, bg, items: [...]}]"""
    data = json.loads(manifest.read_text(encoding="utf-8"))
    bad = 0
    for c in data.get("conversions", []):
        argv = [str(ROOT / c["src"]), "--preset", c["preset"], "--biome", c.get("biome", c["area"]), "--area", c["area"],
                "--name", c["name"], *[str(x) for x in c.get("args", [])]]
        bad += main(argv)
    for comp in data.get("composites", []):
        items = [i.replace("@ROOT@", ROOT.as_posix()) for i in comp["items"]]
        compose(items, int(comp.get("cam_x", 0)), ROOT / comp["out"], bg=comp.get("bg", "#0d1024"))
        print(f"composite: {comp['out']}")
    return 1 if bad else 0


def main(argv: list[str] | None = None) -> int:
    argv = list(sys.argv[1:] if argv is None else argv)
    if argv and argv[0] == "batch":
        return run_batch(Path(argv[1]))
    if argv and argv[0] == "compose":
        ap = argparse.ArgumentParser(prog="bg_pipeline compose")
        ap.add_argument("compose")
        ap.add_argument("--out", required=True)
        ap.add_argument("--cam-x", type=int, default=0)
        ap.add_argument("--item", action="append", required=True, help="layer:path@par,anchor,dy | sprite:path@x,y | ground:y,#hex | hero:x,y (back to front)")
        ap.add_argument("--bg", default="#0d1024")
        return run_compose(ap.parse_args(argv))
    ap = argparse.ArgumentParser(description="Convert a painted background layer to native, palette-true pixels.")
    ap.add_argument("src")
    ap.add_argument("--preset", choices=sorted(PRESETS), required=True)
    ap.add_argument("--biome", help="biome ramp in art/palette.json (default: --area)")
    ap.add_argument("--area", required=True, help="output folder under assets/approved/bg/ (e.g. belltower, yard, dream)")
    ap.add_argument("--name", required=True)
    ap.add_argument("--levels", type=int)
    ap.add_argument("--factor", type=int, help="whole-number downscale factor (default: lands near --target-h)")
    ap.add_argument("--target-h", type=int)
    ap.add_argument("--pad-to", dest="pad_to", type=int, nargs=2, metavar=("W", "H"), help="mirror-pad a slightly small layer up to W x H (0 keeps that side)")
    ap.add_argument("--trim", choices=["none", "v", "both"], help="trim empty rows (v) or rows+columns (both) of cut-outs; default v for cut-outs")
    ap.add_argument("--dither", dest="dither", action="store_true", default=None)
    ap.add_argument("--no-dither", dest="dither", action="store_false")
    ap.add_argument("--reduce", choices=["mean", "median"])
    ap.add_argument("--gamma", type=float)
    ap.add_argument("--local", type=float, help="local contrast boost 0..1")
    ap.add_argument("--warm-split", dest="warm_split", action="store_true", default=None, help="cool pixels cannot reach the warm tail of the ramp (auto for belltower/hollow)")
    ap.add_argument("--no-warm-split", dest="warm_split", action="store_false")
    ap.add_argument("--warm-thr", dest="warm_thr", type=float)
    ap.add_argument("--equalize", type=float, help="0..1 histogram equalisation blend")
    ap.add_argument("--mode-passes", dest="mode_passes", type=int)
    ap.add_argument("--mode-full", dest="mode_full", action="store_true", default=None, help="true 3x3 mode filter (default in every preset)")
    ap.add_argument("--despeckle", dest="mode_full", action="store_false", help="only replace pixels with <2 same-level neighbours (keeps 1 px lines)")
    ap.add_argument("--fringe", type=int)
    ap.add_argument("--smooth-thr", dest="smooth_thr", type=float)
    ap.add_argument("--ramp", type=float, nargs=2, metavar=("LO", "HI"))
    return run_convert(ap.parse_args(argv))


if __name__ == "__main__":
    sys.exit(main())
