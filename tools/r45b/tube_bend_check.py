"""Run 45 lane B: the serpent tube's bends, measured (tools/r45b/boss_look.gd --bends=1 draws them on a transparent viewport).

python tools/r45b/tube_bend_check.py <dir> [--out report.txt]
For every bend_<name>.png / .json: along the path (every sample but the two at each end) the body's width across the path is measured on the drawing itself (march both ways from the path until the alpha ends) and held against 2 x the profile radius there:
  |width - 2 r| <= 2.5 px   no pinch (a gap, a thin neck) and no bulge (an overlap, a fat joint) at any bend;
and the silhouette is ONE piece with no hole (a gap that closes round a transparent pixel).
"""
from __future__ import annotations
import json, sys
from collections import deque
from pathlib import Path
import numpy as np
from PIL import Image


def main() -> int:
    d = Path(sys.argv[1])
    lines, bad = [], 0
    for jp in sorted(d.glob("bend_*.json")):
        meta = json.loads(jp.read_text())
        pts = np.array(meta["pts"], dtype=float)
        radii = meta["radii"]
        a = np.array(Image.open(jp.with_suffix(".png")).convert("RGBA"))[..., 3] > 127
        h, w = a.shape

        def covered(p: np.ndarray) -> bool:
            x, y = int(np.floor(p[0])), int(np.floor(p[1]))
            return 0 <= x < w and 0 <= y < h and bool(a[y, x])

        worst, worst_i = 0.0, -1
        for i in range(2, len(pts) - 2):
            t = pts[i + 1] - pts[i - 1]
            t /= np.linalg.norm(t)
            n = np.array([-t[1], t[0]])
            ext = []
            for sgn in (1.0, -1.0):
                k = 0.0
                while k < 60.0 and covered(pts[i] + n * sgn * k):
                    k += 0.5
                ext.append(k)
            width = ext[0] + ext[1]
            dev = abs(width - 2.0 * radii[i])
            if dev > worst:
                worst, worst_i = dev, i
        # holes and pieces: flood the transparent pixels from the border; any transparent pixel not reached is a hole
        seen = np.zeros_like(a)
        q = deque()
        for x in range(w):
            for y in (0, h - 1):
                if not a[y, x] and not seen[y, x]:
                    seen[y, x] = True; q.append((x, y))
        for y in range(h):
            for x in (0, w - 1):
                if not a[y, x] and not seen[y, x]:
                    seen[y, x] = True; q.append((x, y))
        while q:
            x, y = q.popleft()
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < w and 0 <= ny < h and not a[ny, nx] and not seen[ny, nx]:
                    seen[ny, nx] = True; q.append((nx, ny))
        holes = int((~a & ~seen).sum())
        # connected pieces of the body
        lab = np.zeros(a.shape, dtype=int); comp = 0
        for y in range(h):
            for x in range(w):
                if a[y, x] and lab[y, x] == 0:
                    comp += 1; lab[y, x] = comp; q = deque([(x, y)])
                    while q:
                        cx, cy = q.popleft()
                        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                            nx, ny = cx + dx, cy + dy
                            if 0 <= nx < w and 0 <= ny < h and a[ny, nx] and lab[ny, nx] == 0:
                                lab[ny, nx] = comp; q.append((nx, ny))
        ok = worst <= 2.5 and holes == 0 and comp == 1
        bad += 0 if ok else 1
        lines.append(f"{jp.stem}: worst width deviation {worst:.1f} px at sample {worst_i}, holes {holes}, pieces {comp}  {'ok' if ok else 'FAIL'}")
    lines.append("BENDS " + ("FAIL %d" % bad if bad else "OK: no pinch, no bulge, no hole, one piece"))
    print("\n".join(lines))
    if "--out" in sys.argv:
        Path(sys.argv[sys.argv.index("--out") + 1]).write_text("\n".join(lines) + "\n", encoding="utf-8")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())