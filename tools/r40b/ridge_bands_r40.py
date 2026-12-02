"""Run 40 lane B: the ridge's bands for the R38 layout once it is 9600 px wide (two rooms appended at S5's end, rooms/snow/_build/build_snow.py ridge_end_r40).
A band must be 640 + (room_w - 640) * scroll wide or it ends inside the view. Run 37's far / mid / near were cut for 7680 (1520 / 2752 / 4512): each gets its own
stretch appended (taken from far back in the same band, never mirrored, so nothing repeats inside a 1280 px view; WORLD_RULES R7), joined by a 32 px Bayer cross-fade
of the two pictures (R5). The sky bands are already wide enough. Run 37's files are untouched (R38 SNOW WHOLE OFF and the 7680 layout still read layers.json).
  python tools/r40b/ridge_bands_r40.py   -> art/arenas/snow/ridge/{far,mid,near}_r40.png + layers_r40.json
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
D = ROOT / "art" / "arenas" / "snow" / "ridge"
ROOM_W = 9600
BAY = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]], dtype=np.float32) / 16.0
SRC = {"far": 330, "mid": 980, "near": 1260}  # where each appended stretch is taken from (band px): mountains / ridges / sparse rocks far from the band's end
FADE = 32


def extend(name: str, scroll: float) -> tuple[str, int]:
    a = np.array(Image.open(D / f"{name}.png").convert("RGBA"))
    h, w = a.shape[:2]
    need = int(np.ceil(640 + (ROOM_W - 640) * scroll)) + 2
    if need <= w:
        return f"{name}.png", w
    add = need - w
    s0 = SRC[name]
    src = a[:, s0:s0 + add + FADE]
    assert src.shape[1] == add + FADE, (name, src.shape, add)
    out = np.zeros((h, need, 4), dtype=np.uint8)
    out[:, :w] = a
    # the seam: the last FADE columns of the old picture dissolve into the first FADE columns of the stretch (one Bayer threshold per pixel)
    ys, xs = np.mgrid[0:h, 0:FADE]
    k = (xs + 0.5) / FADE
    take = BAY[ys % 4, (xs + w - FADE) % 4] < k
    old = a[:, w - FADE:w]
    new = src[:, :FADE]
    out[:, w - FADE:w] = np.where(take[..., None], new, old)
    out[:, w:] = src[:, FADE:FADE + add]
    out[..., 3] = np.where(out[..., 3] > 127, 255, 0).astype(np.uint8)
    fn = f"{name}_r40.png"
    Image.fromarray(out).save(D / fn, optimize=True)
    return fn, need


def _hx(h: str) -> np.ndarray:
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], dtype=np.uint8)


def ground_mouth(path: Path) -> int:
    """The mountain's mouth in the far band (SNOW_AUDIT R8): a cloud-shaped cave over a pale disc that floated in the sky over the ridge line. Here the cave is cut INTO a
    mountain: a massif rises round it (filled only where the band is sky, so the cave's icy rim stays in front), lit on its left slope, shadowed right, a dusk-blue snow cap,
    and the pale disc under the cave becomes the snow apron at its foot (a lit lip, then down the ramp into the mountain's body by Bayer steps)."""
    a = np.array(Image.open(path).convert("RGBA"))
    h, w = a.shape[:2]
    disc, rim_lo = _hx("5e6a90"), _hx("767f9e")
    ramp = [_hx(c) for c in ("4a577f", "394572", "2c3764", "222b54")]
    n = 0
    # the apron: the disc's pixels under the cave's dark floor
    x0, x1, y0, y1 = 1100, 1380, 255, 320
    for x in range(x0, min(x1, w)):
        top = None
        for y in range(y0, y1):
            px = a[y, x, :3]
            if a[y, x, 3] > 0 and (np.array_equal(px, disc) or np.array_equal(px, rim_lo)):
                if top is None:
                    top = y
                k = (y - top) / 16.0
                step = int(k) + (1 if (k - int(k)) > BAY[y % 4, x % 4] else 0)
                a[y, x, :3] = ramp[min(2, max(0, step))]  # down to the body's own tone (no dark rim round the old disc)
                n += 1
    # the massif: sky pixels inside the mountain's outline become rock
    from PIL import ImageDraw
    poly = [(1030, 252), (1092, 186), (1146, 158), (1186, 112), (1214, 92), (1236, 78), (1262, 94), (1300, 108), (1338, 136), (1380, 168), (1428, 204), (1480, 246), (1480, 330), (1030, 330)]
    m = Image.new("L", (w, h), 0)
    ImageDraw.Draw(m).polygon(poly, fill=255)
    inside = (np.array(m) > 0) & (a[..., 3] == 0)
    ys, xs = np.nonzero(inside)
    peak_x = 1236
    for y, x in zip(ys, xs):
        lit = x < peak_x - (y - 78) * 0.15
        base = 1 if lit else 2
        d_edge = 0
        for k in range(1, 4):  # within 3 px of the sky above: the ridge's edge
            if y - k >= 0 and a[y - k, x, 3] == 0 and not inside[y - k, x]:
                d_edge = k
                break
        c = ramp[0] if (lit and d_edge in (1, 2)) else ramp[base + (1 if (not lit and BAY[y % 4, x % 4] < 0.25 and (y // 9) % 3 == 0) else 0)]  # a few broken strata lines on the shadowed slope
        if y < 104 and abs(int(x) - peak_x) < 26 - (y - 78) and BAY[y % 4, x % 4] < 0.6:
            c = disc  # the cap: dusk-blue snow, never white
        a[y, x, :3] = c
        a[y, x, 3] = 255
        n += 1
    Image.fromarray(a).save(path, optimize=True)
    return n


def main() -> int:
    lj = json.loads((D / "layers.json").read_text(encoding="utf-8"))
    for L in lj["layers"]:
        nm = L["id"]
        if nm in SRC:
            fn, wd = extend(nm, float(L["scroll"]))
            if nm == "far":
                print("the mouth grounded:", ground_mouth(D / fn), "px")
            L["path"] = f"res://art/arenas/snow/ridge/{fn}"
            print(nm, "->", fn, wd)
    lj["_about"] = "Run 40 B: Run 37's ridge bands extended for the 9600 px R38 layout (tools/r40b/ridge_bands_r40.py); the sky bands as they were."
    (D / "layers_r40.json").write_text(json.dumps(lj, indent=1) + "\n", encoding="utf-8")
    return 0


if __name__ == "__main__":
    sys.exit(main())
