"""Run 63 A (W1, the lead 02:50: every room of a band shows a DIFFERENT part of its skyline): the yard's painted bands B2 DUSK and B3 NIGHTFALL,
each two PixelLab paintings of the same place (style = our tutorial58 far for part 1, part 1 itself for part 2; never a mock-up) joined in a dark
seam, a mirrored edge each side to 1,920 px. Replaces tools/r63a/yard_b3.py.

python tools/r63a/yard_wide.py  ->  art/arenas/yard63/far_b2.png, far_b3.png  (1920x336, alpha 255, palette-snapped like tools/r58y/place_build.py,
                                      near-gold moved to umbra), mid_b2.png, mid_b3.png (960x360: lane W's dark ground band, rows 288+, only)
                                    proofs/r63/a/yard_wide_1x.png (each band at 1x, the seam marked under it) and the seams printed:
                                    SEAM <band> x=<px> (W keeps each room's 640 px window off it: data in art/arenas/yard63/place63.json)
Layout: B2 = [mirror 168][part 1 (watchtower, hall, aqueduct) 792][part 2 (library tower, waterfall, stair) 792][mirror 168], seam at the
mountain slopes; B3 = [mirror 168][part 2 (gate, market, windmill) 792][part 1 (village, bell tower, bridge) 792][mirror 168], seam pines | pines.
Distinct painted skyline per band: 1,584 px (+ 2 x 168 px mirrored edges).
"""
from __future__ import annotations

import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageOps

ROOT = Path(__file__).resolve().parents[2]
C = ROOT / "proofs/r63/a/cands"
OUT = ROOT / "art/arenas/yard63"
W_MID = ROOT / "proofs/r63/a/cands/b3/mid_b3_w_first_pass.png"  # lane W's first pass: its ground band is kept
EDGE = 168
GOLDS = [(255, 201, 52), (255, 240, 138)]
WARM = [(232, 130, 58), (255, 178, 122)]

sys.path.insert(0, str(ROOT / "tools/r58y"))
import place_build as pb  # noqa: E402


def opaque(p: Path) -> Image.Image:
    a = np.array(Image.open(p).convert("RGBA"))
    a[..., 3] = 255
    return Image.fromarray(a)


def band(left: Image.Image, right: Image.Image, grade: bool = False) -> tuple[Image.Image, int]:
    w = EDGE + left.width + right.width + EDGE
    out = Image.new("RGBA", (w, 336))
    out.paste(ImageOps.mirror(left.crop((0, 0, EDGE, 336))), (0, 0))
    out.paste(left, (EDGE, 0))
    out.paste(right, (EDGE + left.width, 0))
    out.paste(ImageOps.mirror(right.crop((right.width - EDGE, 0, right.width, 336))), (EDGE + left.width + right.width, 0))
    a = np.array(out).astype(int)
    for g, wc in zip(GOLDS, WARM):
        m = np.abs(a[..., :3] - np.array(g)).sum(axis=2) < 60
        a[m, 0], a[m, 1], a[m, 2] = wc
    im = Image.fromarray(a.astype(np.uint8))
    if grade:
        im = later(im)
    return pb.snap(im), EDGE + left.width


def later(im: Image.Image) -> Image.Image:
    """W's note (03:15): B2 read as the SAME sunset as B1. The sun gone: the orange band turns rose, the warm violets slide to slate-blue,
    the whole picture a step cooler and darker (the snow in blue shadow), before the palette snap."""
    rgb = im.convert("RGB")
    hsv = np.array(rgb.convert("HSV")).astype(float)  # H, S, V in 0-255
    h, s, v = hsv[..., 0] * 360.0 / 255.0, hsv[..., 1], hsv[..., 2]
    warm = (h >= 5.0) & (h <= 55.0)  # orange / yellow: the sun's band -> rose
    h = np.where(warm, 340.0 + (h - 5.0) * 0.3, h)
    s = np.where(warm, s * 0.75, s)
    violet = (h >= 250.0) & (h < 335.0)  # the warm violets -> slate-blue
    h = np.where(violet, h - (h - 235.0) * 0.45, h)
    v = v * 0.88
    out = np.stack([(h % 360.0) * 255.0 / 360.0, np.clip(s, 0, 255), np.clip(v, 0, 255)], axis=-1).astype(np.uint8)
    o = np.array(Image.fromarray(out, "HSV").convert("RGB")).astype(float)
    o = np.clip(o * np.array([0.92, 0.96, 1.08]), 0, 255)  # a cool cast
    a = np.array(im.convert("RGBA"))
    a[..., :3] = o.astype(np.uint8)
    return Image.fromarray(a)


def mid() -> Image.Image:
    a = np.array(Image.open(W_MID).convert("RGBA"))
    a[:288, :, 3] = 0
    a[a[..., 3] < 128] = 0
    a[a[..., 3] >= 128, 3] = 255
    return Image.fromarray(a)


def b1() -> tuple[Image.Image, int]:
    """B1 EVENING: today's far.png (1048, Run 58's painting + its own inpainted right) + a second painting of the same evening (PixelLab
    cd84d7e3, style = today's far) on its right, joined mountain | mountain at x 1048, an 80 px mirrored edge to 1,920."""
    left = Image.open(ROOT / "art/arenas/tutorial58/far.png").convert("RGBA")
    a = np.array(left)
    a[..., 3] = 255
    left = Image.fromarray(a)
    right = opaque(C / "b1/b1b_792.png")
    edge = 1920 - left.width - right.width
    out = Image.new("RGBA", (1920, 336))
    out.paste(left, (0, 0))
    out.paste(right, (left.width, 0))
    out.paste(ImageOps.mirror(right.crop((right.width - edge, 0, right.width, 336))), (left.width + right.width, 0))
    a = np.array(out).astype(int)
    for g, wc in zip(GOLDS, WARM):
        m = np.abs(a[..., :3] - np.array(g)).sum(axis=2) < 60
        a[m, 0], a[m, 1], a[m, 2] = wc
    return pb.snap(Image.fromarray(a.astype(np.uint8))), left.width


def main() -> None:
    if (C / "b1/b1b_792.png").exists():
        f1, s1 = b1()
        f1.save(OUT / "far_b1.png")
        print(f"SEAM b1 x={s1} width={f1.width}")
        f1.convert("RGB").save(ROOT / "proofs/r63/a/yard_wide_b1_1x.png")
    b2, s2 = band(opaque(C / "b2/b2_792.png"), opaque(C / "b2/b2b_792.png"), grade=True)
    b3, s3 = band(opaque(C / "b3/b3b_792.png"), opaque(C / "b3/b3_792.png"))
    m = mid()
    b2.save(OUT / "far_b2.png")
    b3.save(OUT / "far_b3.png")
    m.save(OUT / "mid_b2.png")
    m.save(OUT / "mid_b3.png")
    print(f"SEAM b2 x={s2} width={b2.width}")
    print(f"SEAM b3 x={s3} width={b3.width}")
    sheet = Image.new("RGB", (b2.width // 2, 336 + 8 + 336 + 8), (11, 9, 18))
    for i, b in enumerate((b2, b3)):
        sheet.paste(b.convert("RGB").resize((b.width // 2, 168), Image.NEAREST), (0, i * 180))
    sheet = sheet.crop((0, 0, b2.width // 2, 360))
    sheet.save(ROOT / "proofs/r63/a/yard_wide_half.png")
    for i, (b, s) in enumerate(((b2, s2), (b3, s3))):
        b.convert("RGB").save(ROOT / f"proofs/r63/a/yard_wide_b{i + 2}_1x.png")


if __name__ == "__main__":
    main()
