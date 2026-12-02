"""Run 40 lane A: WORLD_RULES R11's scan: straight alpha box edges in a band picture (an opaque-to-transparent step that runs > 24 px in one column or one row).
  python tools/r40a/band_edges.py <png> [min_run=25]   -> one line per edge: kind (v/h), column/row, start, length"""
import sys

import numpy as np
from PIL import Image


def edges(a: np.ndarray, min_run: int = 25):
    al = a[..., 3] > 0
    out = []
    # vertical edges: al[y, x] != al[y, x+1] for many consecutive y
    dv = al[:, 1:] != al[:, :-1]
    for x in range(dv.shape[1]):
        col = dv[:, x]
        y = 0
        n = len(col)
        while y < n:
            if col[y]:
                y0 = y
                while y < n and col[y]:
                    y += 1
                if y - y0 >= min_run:
                    out.append(("v", x, y0, y - y0))
            else:
                y += 1
    dh = al[1:, :] != al[:-1, :]
    for y in range(dh.shape[0]):
        row = dh[y, :]
        x = 0
        n = len(row)
        while x < n:
            if row[x]:
                x0 = x
                while x < n and row[x]:
                    x += 1
                if x - x0 >= min_run:
                    out.append(("h", y, x0, x - x0))
            else:
                x += 1
    return out


if __name__ == "__main__":
    a = np.array(Image.open(sys.argv[1]).convert("RGBA"))
    mr = int(sys.argv[2]) if len(sys.argv) > 2 else 25
    e = edges(a, mr)
    for k in e:
        print(*k)
    print("edges:", len(e), "picture", a.shape[1], "x", a.shape[0])
