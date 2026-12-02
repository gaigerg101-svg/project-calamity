"""Run 63 A (G2, lane G's optional ask): the results card's grade letters S / A / B / C in the game's own header face (alagard capitals,
the big area titles' look: tools/r62d/lettering.py's mask + dress), redrawn at 4x by Scale2x twice (every diagonal re-stepped, never
blocks), one set in steel-ivory (cream over steel, ink outline, the shadow down-right: lit from the top left). No gold.

python tools/r63a/grades.py  ->  art/ui/r63/grades/grade_{s,a,b,c}.png (40x56 each, the letter centred, its base on row 50)
                                 proofs/r63/a/grades_3x.png
"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/r62d"))
import lettering as L  # noqa: E402

OUT = ROOT / "art/ui/r63/grades"
W, H = 40, 56


def main() -> None:
    tiles = []
    for ch in "SABC":
        m = L.mask(ch, L.ALA, 16, 1)
        m4 = L.epx(L.epx(m))
        t = L.dress(m4, True, False)
        t = t.crop(t.getbbox())
        assert t.width <= W and t.height <= H, (ch, t.size)
        out = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        out.alpha_composite(t, ((W - t.width) // 2, 52 - t.height))
        assert set(out.getchannel("A").tobytes()) <= {0, 255}
        out.save(OUT / f"grade_{ch.lower()}.png")
        tiles.append(out)
    s = Image.new("RGBA", (4 * (W + 8), H + 8), (26, 21, 38, 255))
    for i, t in enumerate(tiles):
        s.alpha_composite(t, (4 + i * (W + 8), 4))
    s.convert("RGB").resize((s.width * 3, s.height * 3), Image.NEAREST).save(ROOT / "proofs/r63/a/grades_3x.png")
    print("wrote", [f"grade_{c}.png" for c in "sabc"])


if __name__ == "__main__":
    main()
