"""Run 40 lane B, a DRAFT for Run 41 (not wired, not shipped): the Rib Gate's far band with the god's rib as BONE instead of Run 37's symmetric segmented ring
(SNOW_AUDIT J1: "a symmetric arch, two equal pillars, constant width"). Writes previews only:
  1. the ring is lifted out of art/arenas/snow/join/far.png and the band behind it filled row by row from its nearest uncovered neighbours (the far band is horizontal
     mountain bands and sky, so a row-wise fill reads);
  2. tools/r38w/mountain_r39.bone() draws an asymmetric rib at the band's own size (rooted low, a knuckle, a taper, a jagged break with marrow, lit upper left);
  3. it is hazed toward the far band's fog (it is far) and composed over the filled band.
  python tools/r40b/ribgate_draft.py <out_dir>    -> far_before.png, far_draft.png, ba_x2.png
"""
from __future__ import annotations

import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "r38w"))
sys.path.insert(0, str(ROOT / "tools" / "r37a"))
import mountain_r39 as M  # noqa: E402

FAR = ROOT / "art" / "arenas" / "snow" / "join" / "far.png"


def ring_mask(a: np.ndarray) -> np.ndarray:
    """The ring's pixels: its grey-violet stone (r ~ g ~ b within a narrow band, more red than the blue mountains), never the mountains' blues or the sky."""
    rgb = a[..., :3].astype(np.int32)
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    op = a[..., 3] > 0
    greyish = (np.abs(r - g) <= 22) & (b - r <= 26) & (r >= 22)  # (the ring's dark inner face too)
    return op & greyish


def fill_rows(a: np.ndarray, m: np.ndarray) -> np.ndarray:
    """Sky stays sky: per column the skyline is the first opaque pixel the ring did not cover (a covered skyline is interpolated from the nearest open columns); ring pixels
    above it become sky (alpha 0), below it take the nearest uncovered pixel of the same row that is also under the skyline."""
    out = a.copy()
    h, w = m.shape
    sky = np.full(w, -1, dtype=np.int32)
    for x in range(w):
        col = (a[:, x, 3] > 0) & ~m[:, x]
        ys = np.nonzero(col)[0]
        top_ring = np.nonzero(m[:, x])[0]
        if ys.size and (top_ring.size == 0 or ys[0] < top_ring[0]):
            sky[x] = ys[0]
    known = np.nonzero(sky >= 0)[0]
    for x in range(w):
        if sky[x] < 0 and known.size:
            k = np.searchsorted(known, x)
            l_ = known[k - 1] if k > 0 else known[0]
            r_ = known[k] if k < known.size else known[-1]
            sky[x] = int(round(sky[l_] + (sky[r_] - sky[l_]) * ((x - l_) / max(1, r_ - l_)))) if r_ != l_ else sky[l_]
    for x in range(w):
        for y in np.nonzero(m[:, x])[0]:
            if y < sky[x]:
                out[y, x] = 0
    under = np.zeros_like(m)
    for x in range(w):
        under[max(0, sky[x]):, x] = True
    for y in range(h):
        xs = np.nonzero(m[y] & under[y])[0]
        if xs.size == 0:
            continue
        free = np.nonzero(~m[y] & under[y])[0]  # sky dither under the skyline too (the band's right side fades to the dusk by a Bayer mask)
        if free.size == 0:
            continue
        for x in xs:
            k = np.searchsorted(free, x)
            left = free[k - 1] if k > 0 else None
            right = free[k] if k < free.size else None
            src = left if (right is None or (left is not None and x - left <= right - x)) else right
            src = int(src) - ((int(src) - int(x)) % 4) if int(src) - ((int(src) - int(x)) % 4) >= 0 else int(src)  # same column phase mod 4: the dither pattern continues
            if m[y, src]:
                src = left if left is not None else right
            out[y, x] = a[y, src]
    return out


def main() -> int:
    outd = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "proofs" / "r40" / "b" / "ribgate_draft"
    outd.mkdir(parents=True, exist_ok=True)
    a = np.array(Image.open(FAR).convert("RGBA"))
    h, w = a.shape[:2]
    m = ring_mask(a)
    # grow the mask by 1 px (the ring's dark outline)
    g = m.copy()
    g[1:] |= m[:-1]
    g[:-1] |= m[1:]
    g[:, 1:] |= m[:, :-1]
    g[:, :-1] |= m[:, 1:]
    base = fill_rows(a, g)
    rib = M.bone(w, h, seed=71)
    rm = rib[..., 3] > 0
    fog = np.array([0x39, 0x45, 0x72], dtype=np.float32)
    col = rib[..., :3].astype(np.float32) * 0.6 + fog * 0.4  # far: 40 percent into the band's fog
    out = base.copy()
    out[..., :3][rm] = np.clip(col[rm], 0, 255).astype(np.uint8)
    out[..., 3][rm] = 255
    Image.fromarray(a).save(outd / "far_before.png")
    Image.fromarray(out).save(outd / "far_draft.png")
    bg = (255, 0, 255, 255)
    pa = Image.new("RGBA", (w, h), bg)
    pa.alpha_composite(Image.fromarray(a))
    pb = Image.new("RGBA", (w, h), bg)
    pb.alpha_composite(Image.fromarray(out))
    ba = Image.new("RGBA", (w * 2 + 8, h), bg)
    ba.paste(pa, (0, 0))
    ba.paste(pb, (w + 8, 0))
    ba.resize((ba.width * 2, ba.height * 2), Image.NEAREST).save(outd / "ba_x2.png")
    print("ribgate draft:", int(m.sum()), "ring px lifted,", int(rm.sum()), "bone px ->", outd)
    return 0


if __name__ == "__main__":
    sys.exit(main())
