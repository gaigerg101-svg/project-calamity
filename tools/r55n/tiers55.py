"""Run 55 lane N, leftover: tier recolours of the new types for later areas (offline palette swaps, no generation): each kind's whole sheet
re-hued to another area's ramp, the ink (near-black) and the parry / danger ramps kept. Shown on the picture grid for GG's pick
(proofs/r55/pick/n_tiers.png); a tier ships only as its own kind id after GG picks it.
python tools/r55n/tiers55.py"""
from __future__ import annotations

import colorsys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
KEEP = {(0xFF, 0x3B, 0x2F), (0xFF, 0x5A, 0x5A), (0xE0, 0x31, 0x4A), (0xFF, 0xC9, 0x34), (0xFF, 0xF0, 0x8A), (0xE0, 0x8A, 0x14), (0x8A, 0x5A, 0x1E)}
# (name, sheet, hue shift (0-1), saturation scale, value scale)
TIERS = [
    ("Ash Fencer (Wasteland)", ROOT / "assets/enemies/fencer_r54/fencer_r54.png", 0.47, 0.9, 1.0),
    ("Ember Cantor (Wasteland)", ROOT / "assets/enemies/cantor_r55/cantor_r55.png", 0.58, 0.55, 0.9),
    ("Frost Sapper (Snow)", ROOT / "assets/enemies/sapper_r55/sapper_r55.png", 0.50, 0.7, 1.1),
    ("Dusk Fencer (later)", ROOT / "assets/enemies/fencer_r54/fencer_r54.png", 0.12, 1.0, 0.95),
]


def recolour(a: np.ndarray, dh: float, ks: float, kv: float) -> np.ndarray:
    out = a.copy()
    for y, x in zip(*np.where(a[..., 3] > 0)):
        r, g, b = (int(v) for v in a[y, x, :3])
        if (r, g, b) in KEEP or r + g + b < 60:
            continue
        h, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
        h = (h + dh) % 1.0
        s = min(1.0, s * ks)
        v = min(1.0, v * kv)
        rr, gg, bb = colorsys.hsv_to_rgb(h, s, v)
        out[y, x, :3] = (int(rr * 255), int(gg * 255), int(bb * 255))
    return out


def first_cell(sheet: Path) -> Image.Image:
    import json
    js = json.loads(sheet.with_suffix(".json").read_text(encoding="utf-8"))
    cw, ch = js["cell"]
    return Image.open(sheet).convert("RGBA").crop((0, 0, cw, ch))


def main() -> None:
    cells = []
    for name, sheet, dh, ks, kv in TIERS:
        base = first_cell(sheet)
        tier = Image.fromarray(recolour(np.array(base), dh, ks, kv))
        cells.append((name, base, tier))
    cw = max(b.width for _n, b, _t in cells)
    ch = max(b.height for _n, b, _t in cells)
    sheet = Image.new("RGBA", (len(cells) * (cw * 2 + 12), ch + 14), (36, 40, 58, 255))
    d = ImageDraw.Draw(sheet)
    for i, (name, b, t) in enumerate(cells):
        x = i * (cw * 2 + 12)
        sheet.alpha_composite(b, (x, 12))
        sheet.alpha_composite(t, (x + cw, 12))
        d.text((x + 2, 0), name[:22], fill=(230, 220, 120, 255))
    out = ROOT / "proofs/r55/pick/n_tiers.png"
    sheet.save(out)
    sheet.resize((sheet.width * 3, sheet.height * 3), Image.NEAREST).save(ROOT / "proofs/r55/n/work/n_tiers_3x.png")
    print(out)


if __name__ == "__main__":
    main()
