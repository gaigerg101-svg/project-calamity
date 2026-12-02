"""Run 55 lane N: per-tick rows at 1x of baked clips (every drawing repeated for its hold, as the sheet plays it: RULES_E E6 aside), several
variants one above the other, cropped to one box. python tools/r55n/sheet_ticks55.py <out.png> <wrap> <title>=<module>:<var>=<value>:<clip,clip> ...
(the module variable is set before bake_all(); e.g. "drawn=fencer55:USE_KNEEL_LEGS=True:sweep_tell,sweep_strike")."""
from __future__ import annotations

import importlib
import sys
from pathlib import Path

from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))


def main() -> None:
    out, wrap = sys.argv[1], int(sys.argv[2])
    rows = []
    for spec in sys.argv[3:]:
        title, rest = spec.split("=", 1)
        mod_name, var, val, clips = rest.split(":")
        mod = importlib.import_module(mod_name)
        setattr(mod, var.split("=")[0] if "=" in var else var, eval(val))
        baked = mod.bake_all()
        holds = {n: h for n, _f, h in mod.BASE_CLIPS + mod.ATTACK_CLIPS}
        cells, labs = [], []
        for c in clips.split(","):
            for i, im in enumerate(baked[c]):
                for k in range(holds[c][i]):
                    cells.append(im)
                    labs.append(f"{c[:8]}#{i}" if k == 0 else "")
        rows.append((title, cells, labs))
    x0 = y0 = 10 ** 6
    x1 = y1 = 0
    for _t, cs, _l in rows:
        for im in cs:
            b = im.getchannel("A").getbbox()
            if b:
                x0, y0, x1, y1 = min(x0, b[0]), min(y0, b[1]), max(x1, b[2]), max(y1, b[3])
    box = (x0 - 1, y0 - 1, x1 + 1, y1 + 1)
    cw, ch = box[2] - box[0], box[3] - box[1]
    n = max(len(cs) for _t, cs, _l in rows)
    nw = (n + wrap - 1) // wrap
    band = 10 + ch + 9
    sheet = Image.new("RGBA", (wrap * (cw + 1) + 1, nw * len(rows) * band + 2), (40, 44, 58, 255))
    d = ImageDraw.Draw(sheet)
    y = 1
    for w in range(nw):
        for title, cs, labs in rows:
            d.text((2, y), f"{title} t{w * wrap}+", fill=(220, 220, 220, 255))
            for k in range(wrap):
                i = w * wrap + k
                if i >= len(cs):
                    break
                x = 1 + k * (cw + 1)
                sheet.alpha_composite(cs[i].crop(box), (x, y + 10))
                if labs[i]:
                    d.text((x + 1, y + 10 + ch), labs[i], fill=(255, 230, 90, 255))
            y += band
    sheet.save(out)
    print(out, sheet.size)


if __name__ == "__main__":
    main()
