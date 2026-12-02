"""Lane D: painterly grain on a painted band's flat haze (Run 29). The pro model drew the gorge's dark haze in long flat runs
(median run 2, the pixel-step check's FAIL), which reads as a flat fill next to our road/forest paintings (median 1).
Each run of >= MIN same-colour pixels gets one pixel swapped to its nearest neighbour colour in the image's own palette
(the next step of its ramp), placed by a fixed hash, never in rows or checkers (no ordered dither, no dotted line).
usage: python tools/r29/d_grain.py <in.png> <out.png> [--min=4]
"""
from __future__ import annotations

import sys

from PIL import Image


def main() -> int:
    src, dst = sys.argv[1], sys.argv[2]
    mn = 4
    for a in sys.argv[3:]:
        if a.startswith("--min="):
            mn = int(a.split("=", 1)[1])
    im = Image.open(src).convert("RGBA")
    px = im.load()
    w, h = im.size
    pal = sorted({px[x, y][:3] for y in range(h) for x in range(w) if px[x, y][3]}, key=lambda c: 0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2])

    def near(c: tuple, seed: int) -> tuple:
        best = sorted((sum((a - b) ** 2 for a, b in zip(c, o)), o) for o in pal if o != c)
        return best[seed % min(2, len(best))][1]

    n = 0
    for pas in range(2):  # horizontal, then vertical
        for a in range(h if pas == 0 else w):
            run = []
            last = None
            for b in range((w if pas == 0 else h) + 1):
                if b < (w if pas == 0 else h):
                    x, y = (b, a) if pas == 0 else (a, b)
                    p = px[x, y]
                    key = p[:3] if p[3] else None
                else:
                    key = None
                if key is not None and key == last:
                    run.append((x, y))
                else:
                    if last is not None and len(run) >= mn:
                        hsh = (a * 7349 + len(run) * 31 + run[0][0] * 13 + run[0][1] * 17) & 0xFFFF
                        k = 1 + hsh % (len(run) - 2)
                        qx, qy = run[k]
                        px[qx, qy] = (*near(last, hsh), 255)
                        n += 1
                    run = [(x, y)] if key is not None else []
                last = key
    im.save(dst)
    print(f"{dst}: {n} grain px")
    return 0


if __name__ == "__main__":
    sys.exit(main())
