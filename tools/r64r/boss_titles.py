"""Run 64 R (P4): the boss titles' lettering, in the big area titles' own lettering (tools/r62d/lettering.py make("D3C"): alagard capitals by
Scale3x, the two-tone cream / steel fill, the ink outline and shadow, a 44 px canvas, the caps' top at CAP_TOP: exactly what build_big() and
tools/r63a/chapter_title.py write). One file per boss of data/ui/r64_boss_titles.json: art/ui/r64/boss_titles/<id>.png. No generation.

python tools/r64r/boss_titles.py   (prints each file's size; fails on a width over 600 px or an alpha other than 0 / 255)
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/r62d"))
import lettering as L  # noqa: E402

OUT = ROOT / "art/ui/r64/boss_titles"


def main() -> int:
    d = json.loads((ROOT / "data/ui/r64_boss_titles.json").read_text(encoding="utf-8"))
    OUT.mkdir(parents=True, exist_ok=True)
    ref = Image.open(ROOT / "art/ui/r62/titles/forest_big.png")
    bad = 0
    for name, spec in d["bosses"].items():
        t = L.make("D3C", name)
        word = t.crop((0, 0, t.width, t.height - 7))  # dress() puts the rule in the last 7 rows: the game draws the rule
        word = word.crop(word.getbbox())
        out = Image.new("RGBA", (word.width, L.BIG_H), (0, 0, 0, 0))
        out.alpha_composite(word, (0, L.CAP_TOP - 1))
        ok = set(out.getchannel("A").tobytes()) <= {0, 255} and out.width <= 600
        bad += 0 if ok else 1
        p = OUT / ("%s.png" % spec["id"])
        out.save(p)
        print("%s %s %dx%d%s" % (name, p, out.width, out.height, "" if ok else "  FAIL"))
    print("forest_big (the area title) %dx%d" % ref.size)
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
