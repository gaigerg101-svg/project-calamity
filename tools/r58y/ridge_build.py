#!/usr/bin/env python3
"""Run 58 lane Y: the Snow Ridge's ROW A bands (docs/goal58/RIDGE_PLAN.md v2) from the kept batches in proofs/r58/y/raw11..13, and
art/arenas/ridge58/layers.json (what SnowRoom reads with WORLD > R58 RIDGE ON, via R58Ridge.layers_json).

    python tools/r58y/ridge_build.py [--far_y=40] [--mid_y=150]

far_r58.png (moonlit range, a warm horizon glow and beacons; transparent sky) and mid_r58.png (pale moonlit snowfields: the calm light band
behind both walk lines), palette-snapped to art/palette.json `extended`, alpha 0 / 255. Each band is used twice across the ridge: itself, then
its MIRROR placed right after it (a seamless join with no loop-seam call; no piece more than twice: the lead's ruling 12:14). The sky
dissolve (sky_warm / sky_cool) and the near band are today's, copied from layers_r41.json unchanged. Widths needed at the live rates over
10,560 px: far 0.125 -> 1,960; mid 0.3 -> 3,808.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/r58y"))
import place_build as pb  # noqa: E402  (the snap / squeeze helpers)

RAW = ROOT / "proofs/r58/y"
OUT = ROOT / "art/arenas/ridge58"
TODAY = ROOT / "art/arenas/snow/ridge/layers_r41.json"
ROOM_W = 10560


def _cool() -> "object":
    import numpy as np
    pal = json.loads((ROOT / "art/palette.json").read_text())
    hexes = [c["hex"] for c in pal["extended"] if not c.get("ramp", c.get("name", "")).startswith("hollow")]
    hexes = [h for h in hexes if h.lower() not in {"#0c1823", "#12242f", "#193340", "#21434d", "#2c545b", "#3b666a", "#507a76", "#6a8e83", "#8aa28f", "#aab394", "#c8b890", "#e0c488", "#070e15"}]
    return np.array([[int(h[i:i + 2], 16) for i in (1, 3, 5)] for h in hexes], dtype=float)


COOL = _cool()


def latest(*names: str) -> Path:
    for n in names:
        p = RAW / n
        if p.exists():
            return p
    raise FileNotFoundError(names)


BAYER = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]
WARM = [(0x44, 0x30, 0x60), (0x5b, 0x3d, 0x6e), (0x77, 0x4a, 0x78), (0x94, 0x58, 0x7a), (0xb0, 0x68, 0x7a), (0xc9, 0x7f, 0x6e), (0xdc, 0x9a, 0x64)]


def warm_horizon(im: Image.Image, h: int = 26) -> Image.Image:
    """A low warm afterglow painted into the transparent sky right above the ridgeline (yard ramp, never gold): strongest at the band's left
    end (where s4's "dusk turns to night" is seen) fading out by x 760; ordered dither for its fade (translucency only by dither), opaque
    pixels. And a dithered warm halo (radius 7) round every warm pixel already in the picture (the beacon fires, the horizon dabs)."""
    import numpy as np
    a = np.array(im.convert("RGBA"))
    H, W = a.shape[:2]
    op = a[..., 3] > 0
    for x in range(W):
        ys = np.where(op[:, x])[0]
        if not len(ys):
            continue
        top = int(ys[0])
        s = max(0.0, 1.0 - x / 760.0)
        if s <= 0:
            continue
        for d in range(1, h + 1):
            y = top - d
            if y < 0 or op[y, x]:
                continue
            v = s * (1.0 - d / h) ** 1.4 * 5.0  # up to WARM[4] (a rose afterglow): the amber steps stay for the beacons' cores
            lv = int(v)
            if (v - lv) * 16 > BAYER[y % 4][x % 4]:
                lv += 1
            if lv <= 0:
                continue
            c = WARM[min(lv, len(WARM)) - 1]
            if (BAYER[y % 4][x % 4] + d) % 3 == 0 and lv < 3:
                continue  # a thinner, stippled top
            a[y, x] = [c[0], c[1], c[2], 255]
    rgb = a[..., :3].astype(int)
    warm = op & (rgb[..., 0] > 180) & (rgb[..., 0] > rgb[..., 2] + 60)
    for (y, x) in zip(*np.where(warm)):
        for dy in range(-7, 8):
            for dx in range(-7, 8):
                yy, xx = y + dy, x + dx
                r2 = dx * dx + dy * dy
                if 0 <= yy < H and 0 <= xx < W and 4 < r2 <= 49 and a[yy, xx, 3] == 0:
                    if BAYER[yy % 4][xx % 4] < 16 * (1.0 - r2 / 49.0) * 0.6:
                        c = WARM[3] if r2 < 20 else WARM[2]
                        a[yy, xx] = [c[0], c[1], c[2], 255]
    return Image.fromarray(a)


PROP_BOXES = [(7, 49, 89, 131), (81, 86, 128, 130), (134, 93, 186, 129), (191, 83, 274, 130), (275, 70, 338, 131)]  # raw18/mp_0.png
PROP_PLAN = [(150, 0, 168), (430, 1, 172), (690, 3, 176), (960, 4, 170), (1230, 2, 174), (1490, 0, 166), (1770, 3, 178)]  # (x, piece, foot y)


def mid_props(src: Image.Image) -> Image.Image:
    """Seven small drawn pieces (wind-bent pines, a cairn, a fence, stream rocks, a ruin stub: batch 18a, in the mid's own style) stood
    on the band's snowfield every ~280 px, so no screen of the ridge is an empty field; toned with the band afterwards."""
    p = RAW / "raw18/mp_0.png"
    if not p.exists():
        return src
    sheet = Image.open(p).convert("RGBA")
    out = src.copy()
    for x, k, foot in PROP_PLAN:
        b = PROP_BOXES[k]
        piece = sheet.crop(b)
        out.alpha_composite(piece, (x - piece.width // 2, foot - piece.height))
    return out


def shadow_foot(im: Image.Image, y0: int) -> Image.Image:
    """From row y0 down, every snow pixel (lum >= 0.3) remapped into [0.18, 0.30] (blue snow in the slope's shadow), ramped in over 24 rows
    (no hard line); rock and pine stay as they are (<= 0.17)."""
    import numpy as np
    a = np.array(im.convert("RGBA")).astype(float)
    rgb = a[..., :3] / 255.0
    L = 0.2126 * rgb[..., 0] + 0.7152 * rgb[..., 1] + 0.0722 * rgb[..., 2]
    H, W = a.shape[:2]
    # the shadow's top follows a slow wave (+/- 18 px, two periods) and fades in over 40 rows: never a straight line across the band
    xs = np.arange(W)
    top = y0 + 18.0 * np.sin(xs * 0.0061) + 8.0 * np.sin(xs * 0.023 + 1.3)
    w = np.clip((np.arange(H)[:, None] - top[None, :]) / 40.0, 0.0, 1.0)
    snow = (L >= 0.3) & (a[..., 3] > 0)
    Ln = 0.18 + (np.clip(L, 0.3, 0.75) - 0.3) * (0.12 / 0.45)
    # an ORDERED DITHER between the snow's own tone and its shadow tone (4x4 Bayer against the ramp's weight): no in-between colours (they
    # snapped to greens: the 14:19 look), a stippled edge, translucency only by dither
    by = np.array(BAYER, dtype=float)
    thr = (by[np.arange(H)[:, None] % 4, np.arange(W)[None, :] % 4] + 0.5) / 16.0
    Lt = np.where(snow & (w > thr), Ln, L)
    scale = np.where(L > 1e-4, Lt / np.maximum(L, 1e-4), 1.0)[..., None]
    a[..., :3] = np.clip(rgb * scale, 0, 1) * 255
    return Image.fromarray(a.astype(np.uint8))


def pale_drift(im: Image.Image, y0: int) -> Image.Image:
    """From row y0 down (what stands behind s4's walk line at the ridge's start, the hut spot included), every snow pixel (lum >= 0.3)
    remapped into [0.64, 0.76] (the moonlit drift); rock and pine stay dark. The game's night tint takes ~30 % off on screen."""
    import numpy as np
    a = np.array(im.convert("RGBA")).astype(float)
    rgb = a[..., :3] / 255.0
    L = 0.2126 * rgb[..., 0] + 0.7152 * rgb[..., 1] + 0.0722 * rgb[..., 2]
    sel = np.zeros(L.shape, bool)
    sel[y0:] = True
    sel &= (L >= 0.3) & (a[..., 3] > 0)
    Ln = 0.64 + (np.clip(L, 0.3, 0.72) - 0.3) * (0.12 / 0.42)
    scale = np.where(sel, Ln / np.maximum(L, 1e-4), 1.0)[..., None]
    a[..., :3] = np.clip(rgb * scale, 0, 1) * 255
    return Image.fromarray(a.astype(np.uint8))


def split_values(im: Image.Image, hero: float, gap: float = 0.125) -> Image.Image:
    """The mid's values kept OUT of the hero's band (his drawing's median luminance +/- gap): the snow (lum >= 0.2) remapped into
    [hero + gap, 0.62] (pale, calm), the rock and pine (lum < 0.2) into [0.05, hero - gap]; hue kept (the RGB scaled), then snapped."""
    import numpy as np
    a = np.array(im.convert("RGBA")).astype(float)
    rgb = a[..., :3] / 255.0
    L = 0.2126 * rgb[..., 0] + 0.7152 * rgb[..., 1] + 0.0722 * rgb[..., 2]
    hi0, lo1 = hero + gap, hero - gap
    Ln = np.where(L >= 0.2, hi0 + (np.clip(L, 0.2, 0.62) - 0.2) * (0.62 - hi0) / 0.42, 0.05 + np.clip(L, 0.0, 0.2) * (lo1 - 0.05) / 0.2)
    scale = np.where(L > 1e-4, Ln / np.maximum(L, 1e-4), 0)[..., None]
    a[..., :3] = np.clip(rgb * scale, 0, 1) * 255
    return Image.fromarray(a.astype(np.uint8))


def pad_bottom(im: Image.Image, n: int) -> Image.Image:
    """n more rows under the band: each column's lowest opaque colour carried down (flat, unseen behind the ground)."""
    import numpy as np
    a = np.array(im)
    H, W = a.shape[:2]
    out = np.zeros((H + n, W, 4), dtype=a.dtype)
    out[:H] = a
    for x in range(W):
        ys = np.where(a[:, x, 3] > 0)[0]
        if len(ys):
            out[H:, x] = a[ys[-1], x]
    return Image.fromarray(out)


def slope_join(im: Image.Image, x0: int, k: int) -> Image.Image:
    """Where a taller piece starts at x0 beside a lower one, cut the taller one's top so its silhouette climbs from the lower one's height
    to its own over k px (the cut pixels become transparent sky: no new pixels, no seam line)."""
    import numpy as np
    a = np.array(im)
    op = a[..., 3] > 0

    def top(x: int) -> int:
        ys = np.where(op[:, x])[0]
        return int(ys[0]) if len(ys) else a.shape[0]
    t_low = top(x0 - 1)
    t_high = top(x0)
    if t_high >= t_low:
        return im
    for x in range(x0, min(a.shape[1], x0 + k)):
        allowed = round(t_low + (t_high - t_low) * (x - x0) / k)
        a[:allowed, x] = 0
    return Image.fromarray(a)


def main() -> int:
    opts = dict(s[2:].split("=", 1) for s in sys.argv[1:] if s.startswith("--") and "=" in s)
    far_y = int(opts.get("far_y", 10))
    mid_y = int(opts.get("mid_y", 100))  # the pale snow behind both walk lines: s4 (screen y 260-320) and s5 (the camera 75 px higher)
    OUT.mkdir(parents=True, exist_ok=True)
    far = Image.open(latest("raw13/far_B.png", "raw12/far_A.png")).convert("RGBA")
    far = far.crop((0, 0, far.width, 320))  # the panel's bottom outline (rows 321-323) cut
    far = pb.snap(far)
    far = warm_horizon(far)  # the second light temperature (the lead 12:14): the last of the dusk behind the peaks, the beacons' halos
    src = Image.open(latest("raw13/mid_D.png", "raw13/mid_C.png", "raw13/mid_B.png", "raw12/mid_A.png")).convert("RGBA")
    src = mid_props(src)  # the judges (14:48): 'a big, empty, pale snow field': drawn mid-ground pieces along the band
    # the painted pieces came back in two keys (the first seed dusky, its extensions pale): each piece is squeezed to the SAME luminance range
    # so the joins at x 512 and x 1302 do not step in value (the 12:58 look: a hard dark | pale edge at 1302)
    cuts = [0, 512, 1302, src.width]  # (mid_C adds 256 px at the right: inside the last piece)
    mid = Image.new("RGBA", src.size, (0, 0, 0, 0))
    for a0, a1 in zip(cuts, cuts[1:]):
        mid.alpha_composite(pb.squeeze(src.crop((a0, 0, a1, src.height)), 0.16, 0.62, 0.9), (a0, 0))  # snow behind him >= 0.12 off his median (0.29): lighter
    mid = split_values(mid, 0.288)  # nothing behind him within 0.12 of his own value: snow lifted to >= 0.42, rock and pine kept <= 0.17
    # behind s4's walk line (the band's lower rows) the snow lies in SHADOW: measured 14:15, the hero as drawn ON SCREEN is lum 0.31-0.33
    # (lit) and the room's night tint takes ~42 % off every band, so the palest drift reaches 0.38-0.42 on screen (0.04-0.09 off him);
    # the shadowed foot reads >= 0.14 off him at every spot (the bar: >= 0.12)
    mid = shadow_foot(mid, 150)
    mid = pb.snap(mid, COOL)
    mid = pb.snap(mid)
    mid = slope_join(mid, 512, 90)  # the x 512 join: the first seed's hill rose straight up there: its top now slopes in over 90 px (free)
    mid = pad_bottom(mid, 48)  # the band's bottom edge never shows between the walk line's dips (its last row carried down)
    far.save(OUT / "far_r58.png")
    mid.save(OUT / "mid_r58.png")
    need_far = ROOM_W * 0.125 + 640
    need_mid = ROOM_W * 0.3 + 640
    today = json.loads(TODAY.read_text())
    # the cool night sky only: the warm sky's brown-grey cloud smudges at the ridge's start read as STAINS to both blind judges (14:48);
    # the dusk is carried by the far's own afterglow and beacons
    layers = [d for d in today["layers"] if d["id"] == "sky_cool"]
    layers += [
        {"id": "far_r58", "path": "res://art/arenas/ridge58/far_r58.png", "scroll": 0.125, "x": 0, "y": far_y},
        {"id": "far_r58m", "path": "res://art/arenas/ridge58/far_r58.png", "scroll": 0.125, "x": far.width, "y": far_y, "flip": True},
        # the mirror FIRST: the ridge's start sees the band's clean right end (the x 512 / 1302 joins fall where the camera is higher, s5)
        {"id": "mid_r58m", "path": "res://art/arenas/ridge58/mid_r58.png", "scroll": 0.3, "x": 0, "y": mid_y, "flip": True},
        {"id": "mid_r58", "path": "res://art/arenas/ridge58/mid_r58.png", "scroll": 0.3, "x": mid.width, "y": mid_y},
    ]
    layers += [d for d in today["layers"] if d["id"].startswith("near")]
    doc = {
        "_about": "Run 58 Y (WORLD > R58 RIDGE, docs/goal58/RIDGE_PLAN.md v2 ROW A): new far and mid for the live ridge (ridge_r38: 10,560 px), each used twice (itself, then its mirror); the sky dissolve and the near band are today's (layers_r41.json). Written by tools/r58y/ridge_build.py.",
        "covers": {"far": [2 * far.width, round(need_far)], "mid": [2 * mid.width, round(need_mid)]},
        "layers": layers,
    }
    (OUT / "layers.json").write_text(json.dumps(doc, indent=1))
    print("ridge_build: far", far.size, "x2 =", 2 * far.width, "need", round(need_far), "| mid", mid.size, "x2 =", 2 * mid.width, "need", round(need_mid))
    return 0 if 2 * far.width >= need_far and 2 * mid.width >= need_mid else 1


if __name__ == "__main__":
    sys.exit(main())
