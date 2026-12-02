"""Run 48 M: one review sheet per batch of takes: per row X | the picked frame(s) | Y at 2x, labelled (python tools/r48m/review.py <out.png> <take[:frame]> ...)."""
import sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw
sys.path.insert(0, str(Path(__file__).parent))
import inbetween as ib  # noqa: E402


def main(argv: list[str]) -> int:
    out = Path(argv[1])
    sh = ib._sheets()
    rows = []
    for tok in argv[2:]:
        take, _, fr = tok.partition(":")
        j = ib._jobs()[take]
        x, y = ib._xy(j, sh)
        raw = ib._frames(take)
        ramp = ib._ramp_for(None, sh, x, y)
        frames = [int(f) for f in fr.split("+")] if fr else []
        if not frames:
            cells = [ib.clean(f, sh, x, y, ramp)[0] for f in raw[1:]]
            sc = ib._score(sh, x, y, cells)
            frames = [min(sc, key=lambda r: max(r[1], r[2]))[0] + 1]
        cells = [sh.cell(x)] + [ib.clean(raw[f], sh, x, y, ramp)[0] for f in frames] + [sh.cell(y)]
        labs = [f"{take} X {x}"] + [f"f{f}" for f in frames] + [f"Y {y}"]
        rows.append((cells, labs))
    k = 2
    ncol = max(len(c) for c, _ in rows)
    im = Image.new("RGBA", (ncol * 160 * k, len(rows) * (128 * k + 12)), (38, 46, 74, 255))
    d = ImageDraw.Draw(im)
    for r, (cells, labs) in enumerate(rows):
        for c, (cell, lab) in enumerate(zip(cells, labs)):
            x0, y0 = c * 160 * k, r * (128 * k + 12)
            im.alpha_composite(Image.fromarray(np.ascontiguousarray(cell)).resize((160 * k, 128 * k), Image.NEAREST), (x0, y0 + 12))
            d.text((x0 + 2, y0), lab, fill=(255, 255, 255, 255))
    im.convert("RGB").save(out)
    print(out)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
