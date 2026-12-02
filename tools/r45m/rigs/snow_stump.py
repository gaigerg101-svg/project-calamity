"""Run 45 lane M: the Rime Stump's redone sheet = the Mawroot's PixelLab sheet (assets/enemies/forest/mawroot/mawroot_r45.png) recoloured for the Snow (the same swap idea as tools/r38/e_stump_art.py:
bark -> dusk slate, frost on the upward faces, outline and any red untouched). The colours are ranked by luminance and mapped onto the slate ramp, so the PixelLab shading survives.
python tools/r45m/rigs/snow_stump.py   # -> assets/enemies/snow/stump/stump_r45.png + the extra entry in stump.json + proofs/r45/m/snow_stump/stump_r45_x3.png
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import clipkit as ck  # noqa: E402

ROOT = ck.ROOT
SRC = ROOT / "assets/enemies/forest/mawroot/mawroot_r45.png"
OUT = ROOT / "assets/enemies/snow/stump/stump_r45.png"
RAMP = [(0x1a, 0x21, 0x42), (0x22, 0x2b, 0x54), (0x2c, 0x37, 0x64), (0x39, 0x45, 0x72), (0x4a, 0x57, 0x7f), (0x5e, 0x6a, 0x90), (0x7a, 0x8c, 0xb8), (0xa8, 0xbc, 0xd8)]
FROST = [(0x7a, 0xa0, 0xc8), (0xb8, 0xd8, 0xee), (0xe8, 0xf4, 0xfa)]


def lum(c: tuple[int, int, int]) -> float:
    return 0.3 * c[0] + 0.59 * c[1] + 0.11 * c[2]


def main() -> None:
    a = np.array(Image.open(SRC).convert("RGBA"))
    src = a.copy()
    op = a[..., 3] > 0
    cols = sorted({tuple(int(v) for v in a[y, x, :3]) for y, x in zip(*np.nonzero(op))}, key=lum)
    ink = [c for c in cols if lum(c) < 22]  # the outline and the mouth's black stay
    body = [c for c in cols if lum(c) >= 22]
    # rank -> ramp: the darkest body colour on the ramp's 2nd step, the lightest on its top (an even spread)
    mp: dict[tuple[int, int, int], tuple[int, int, int]] = {}
    for i, c in enumerate(body):
        mp[c] = RAMP[1 + round(i * (len(RAMP) - 2) / max(len(body) - 1, 1))]
    for c in ink:
        mp[c] = c
    for c in body:  # a strongly red or orange colour (a tell, an eye) keeps its hue
        if c[0] > c[1] * 1.5 and c[0] > c[2] * 1.5:
            mp[c] = c
    for y, x in zip(*np.nonzero(op)):
        a[y, x, :3] = mp[tuple(int(v) for v in src[y, x, :3])]
    H = 112
    n = 0
    for y in range(1, a.shape[0]):  # frost on lit faces that look up (the first row of a cell never frosts)
        if y % H == 0:
            continue
        for x in range(a.shape[1]):
            if src[y, x, 3] == 0:
                continue
            c = tuple(int(v) for v in src[y, x, :3])
            if c in ink or lum(c) < lum(body[len(body) * 2 // 3]):
                continue
            up = src[y - 1, x, 3] == 0 or tuple(int(v) for v in src[y - 1, x, :3]) in ink
            if up:
                a[y, x, :3] = FROST[2] if (x * 7 + y * 3) % 5 == 0 else FROST[1]
                n += 1
            elif y >= 2 and y % H != 1:
                up2 = src[y - 2, x, 3] == 0 or tuple(int(v) for v in src[y - 2, x, :3]) in ink
                if up2 and (x + y) % 2 == 0:
                    a[y, x, :3] = FROST[0] if (x % 3) else FROST[1]
    OUT.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray(a, "RGBA").save(OUT)
    meta_path = OUT.parent / "stump.json"
    meta = json.loads(meta_path.read_text(encoding="utf-8"))
    ent = json.loads((ROOT / "assets/enemies/forest/mawroot/mawroot.json").read_text(encoding="utf-8"))["extra"][0]
    ent["png"] = OUT.name
    meta["extra"] = [e for e in meta.get("extra", []) if e.get("png") != OUT.name] + [ent]
    meta_path.write_text(json.dumps(meta, indent=1), encoding="utf-8", newline="\n")
    pg = ROOT / "proofs/r45/m/snow_stump"
    pg.mkdir(parents=True, exist_ok=True)
    im = Image.fromarray(a, "RGBA")
    big = im.resize((im.width * 2, im.height * 2), Image.NEAREST)
    bg = Image.new("RGBA", big.size, (28, 36, 64, 255))
    bg.alpha_composite(big)
    bg.save(pg / "stump_r45_x2.png")
    print("frost px", n, "->", OUT, im.size)


if __name__ == "__main__":
    main()
