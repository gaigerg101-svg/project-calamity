"""Run 29 W: puts each frame's hero_screen (frames.json) on the hero as drawn. The engine's feet point and the captured picture can be a
few ticks apart while he runs (seen in the join strip: the box beside him), so the value check measured the painting. w_strip.gd stores
"hero_hist" (his feet on screen this tick and the 11 before, under this frame's camera); one lag for the whole strip is picked: the one whose
boxes hold the most pixels of colours never found in their 32 px ring (the checks' own hero rule, tools/r29/checks.py).
Keeps the engine's value as "hero_screen_engine".
  python tools/r29/w_refine_hero.py <frames dir>
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image


def unique_count(packed: np.ndarray, x: int, y: int) -> int:
    h, w = packed.shape[:2]
    bx0, bx1, by0, by1 = max(0, x - 14), min(w, x + 14), max(0, y - 48), min(h, y)
    if bx1 <= bx0 or by1 <= by0:
        return 0
    rx0, rx1, ry0, ry1 = max(0, bx0 - 32), min(w, bx1 + 32), max(0, by0 - 32), min(h, by1 + 32)
    ring = np.zeros((h, w), dtype=bool)
    ring[ry0:ry1, rx0:rx1] = True
    ring[by0:by1, bx0:bx1] = False
    return int((~np.isin(packed[by0:by1, bx0:bx1], np.unique(packed[ring]))).sum())


def main() -> None:
    d = Path(sys.argv[1])
    fj = d / "frames.json"
    index = json.loads(fj.read_text(encoding="utf-8"))
    frs = [fr for fr in index.get("frames", []) if fr.get("hero_hist")]
    packs = {}
    for fr in frs:
        img = np.asarray(Image.open(d / fr["file"]).convert("RGB"))
        packs[fr["file"]] = (img[..., 0].astype(np.int64) << 16) | (img[..., 1].astype(np.int64) << 8) | img[..., 2].astype(np.int64)
    def at(h: list, k: int) -> list:
        """His feet k ticks from now (k < 0: the past, from the history; k > 0: ahead, at this tick's velocity)."""
        if k <= 0:
            return h[min(-k, len(h) - 1)]
        v = [h[0][0] - h[1][0], h[0][1] - h[1][1]] if len(h) > 1 else [0, 0]
        return [h[0][0] + v[0] * k, h[0][1] + v[1] * k]

    best_lag, best = 0, -1
    for lag in range(-11, 12):
        tot = 0
        for fr in frs:
            p = at(fr["hero_hist"], lag)
            tot += unique_count(packs[fr["file"]], int(p[0]), int(p[1]))
        if tot > best:
            best, best_lag = tot, lag
    for fr in frs:
        fr["hero_screen_engine"] = fr.get("hero_screen_engine", fr["hero_screen"])
        p = at(fr["hero_hist"], best_lag)
        fr["hero_screen"] = [int(p[0]), int(p[1])]
    index["hero_lag_ticks"] = best_lag
    fj.write_text(json.dumps(index, indent=1), encoding="utf-8")
    print(f"W REFINE {d}: picture vs engine {best_lag:+d} ticks over {len(frs)} frames")


if __name__ == "__main__":
    main()
