"""Run 63 A (lane G's ask): the chapter card's header in the six big area titles' own lettering (tools/r62d/lettering.py build_big: alagard
capitals by Scale3x, the two-tone fill, the ink outline and shadow, a 44 px canvas, the caps' top at CAP_TOP).

python tools/r63a/chapter_title.py  ->  art/ui/r62/titles/chapter_big.png ("CHAPTER 1")
"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/r62d"))
import lettering as L  # noqa: E402


def main() -> None:
    t = L.make("D3C", "CHAPTER 1")
    word = t.crop((0, 0, t.width, t.height - 7))
    word = word.crop(word.getbbox())
    out = Image.new("RGBA", (word.width, L.BIG_H), (0, 0, 0, 0))
    out.alpha_composite(word, (0, L.CAP_TOP - 1))
    assert set(out.getchannel("A").tobytes()) <= {0, 255}
    p = ROOT / "art/ui/r62/titles/chapter_big.png"
    out.save(p)
    ref = Image.open(ROOT / "art/ui/r62/titles/wasteland_big.png")
    print("wrote", p, out.size, "wasteland_big", ref.size, "bbox", out.getbbox(), ref.getbbox())


if __name__ == "__main__":
    main()
