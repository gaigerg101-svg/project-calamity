"""Run 20 C (R1, the transformation's exit: "replace the grey code-drawn shards with real glass from pixelfx"): pixelfx's shatter
(assets/wip/fx/alt_ice_shatter, frames 11-20: the burst and the fall) recoloured to the rose window's own glass, palette colours only.
python tools/r20/anim_glass.py -> assets/cutscenes/glass/glass_burst.png (10 cells of 178x70) + glass_burst.json
"""
from __future__ import annotations

import json
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "assets/wip/fx/alt_ice_shatter"
OUT = ROOT / "assets/cutscenes/glass"
# teal ice ramp -> the rose window's glass (DebrisWipe.GLASS: deep blue, blue, violet, night blue) and its lead/ivory
MAP = {
    (0xf8, 0xf2, 0xe0): (0xb5, 0xb4, 0xd0),  # the white flash of the break -> steel (no full-bright pane: the danger stays brightest)
    (0x0c, 0x3f, 0x4c): (0x19, 0x05, 0x7b),
    (0x2e, 0xd0, 0xbe): (0x35, 0x74, 0xf7),
    (0x14, 0x80, 0x8a): (0x22, 0x3c, 0x9e),
    (0x9a, 0xf5, 0xdc): (0xa8, 0x6e, 0xed),
    (0xb5, 0xb4, 0xd0): (0x76, 0x6c, 0x98),
}


def main() -> None:
    d = json.loads((SRC / "alt_ice_shatter.json").read_text(encoding="utf-8"))
    im = Image.open(SRC / "alt_ice_shatter.png").convert("RGBA")
    frames = d["frames"][11:21]
    w, h = frames[0]["frame"]["w"], frames[0]["frame"]["h"]
    out = Image.new("RGBA", (w * len(frames), h), (0, 0, 0, 0))
    for i, f in enumerate(frames):
        r = f["frame"]
        cell = im.crop((r["x"], r["y"], r["x"] + w, r["y"] + h))
        px = cell.load()
        for y in range(h):
            for x in range(w):
                p = px[x, y]
                if p[3] > 0:
                    c = MAP.get(p[:3], p[:3])
                    px[x, y] = (c[0], c[1], c[2], 255)
                else:
                    px[x, y] = (0, 0, 0, 0)
        out.alpha_composite(cell, (i * w, 0))
    OUT.mkdir(parents=True, exist_ok=True)
    out.save(OUT / "glass_burst.png")
    (OUT / "glass_burst.json").write_text(json.dumps({"source": "pixelfx alt_ice_shatter frames 11-20, recoloured (tools/r20/anim_glass.py)",
                                                      "cell": [w, h], "n": len(frames), "anchor": [w // 2, h - 6]}), encoding="utf-8")
    big = out.resize((out.width * 2, out.height * 2), Image.NEAREST)
    bg = Image.new("RGBA", big.size, (38, 36, 54, 255))
    bg.alpha_composite(big)
    bg.save(ROOT / "proofs/r20/c/glass_burst_sheet.png")


if __name__ == "__main__":
    main()
