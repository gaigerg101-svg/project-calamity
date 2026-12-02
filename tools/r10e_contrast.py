#!/usr/bin/env python3
"""Run 10 lane E: contrast of the hero, the nearest dummy and the nearest lantern against what is behind them, per room, from the
stills of tools/r10e_room_stills.gd (proofs/r10/e/raw/<room>_<tag>.png and <room>_<tag>_no_<subject>.png).

The subject's pixels are exactly the pixels that change when it is hidden (largest connected blob of the difference). Two numbers:
  ratio  WCAG contrast ratio (L1 + 0.05) / (L2 + 0.05) of the mean relative luminance of the subject's pixels vs the mean luminance of
         what is behind it (the hidden frame over the subject's pixels dilated by 3 px). Same idea as the Run 08 audit (V13).
  edge   mean |L*| difference (CIELAB lightness, 0..100) between each silhouette edge pixel and the background pixel just outside it:
         how hard his outline reads. A 1 px rim raises it even when the mean barely moves.
Writes proofs/r10/e/contrast_<tag>.json and prints a table. With --sheet it also writes proofs/r10/e/<room>_<tag>.png (1x copy) and
<room>_<tag>_hero3x.png (a 3x crop round the hero, 120 x 90 game px).

  python tools/r10e_contrast.py before [--sheet]
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = Path(__file__).resolve().parent.parent
RAW = ROOT / "proofs" / "r10" / "e" / "raw"
OUT = ROOT / "proofs" / "r10" / "e"
ROOMS = ["movement_lab", "combat_lab", "rain_room", "bright_room", "pitch_room"]
SUBJECTS = ["hero", "dummy", "lantern"]


def lin(c: np.ndarray) -> np.ndarray:
    c = c / 255.0
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def rel_lum(img: np.ndarray) -> np.ndarray:
    l = lin(img[..., :3].astype(np.float64))
    return 0.2126 * l[..., 0] + 0.7152 * l[..., 1] + 0.0722 * l[..., 2]


def lstar(y: np.ndarray) -> np.ndarray:
    return np.where(y > 216 / 24389, 116 * np.cbrt(y) - 16, y * 24389 / 27)


BOX = {"hero": (-14, -58, 14, 2), "dummy": (-18, -52, 18, 2), "lantern": (-12, -40, 12, 12)}


def measure(a: np.ndarray, b: np.ndarray, box: tuple[int, int, int, int] | None = None) -> dict | None:
    diff = np.any(a[..., :3] != b[..., :3], axis=-1)
    if box is not None:  # only the subject's own drawing, not the light it carries (the Pitch-black room's hero light, a lantern's glow)
        keep = np.zeros_like(diff)
        keep[max(0, box[1]):max(0, box[3]) + 1, max(0, box[0]):max(0, box[2]) + 1] = True
        diff &= keep
    lab, n = ndimage.label(ndimage.binary_closing(diff, iterations=2))
    if n == 0:
        return None
    sizes = ndimage.sum(diff, lab, range(1, n + 1))
    k = int(np.argmax(sizes)) + 1
    mask = (lab == k) & diff
    ya, yb = rel_lum(a), rel_lum(b)
    behind = ndimage.binary_dilation(mask, iterations=3)
    l1 = float(ya[mask].mean())
    l2 = float(yb[behind].mean())
    hi, lo = max(l1, l2), min(l1, l2)
    ratio = (hi + 0.05) / (lo + 0.05)
    # edge: subject pixels with an outside 4-neighbour; compare with that neighbour in the hidden frame
    la, lb = lstar(ya), lstar(yb)
    diffs: list[float] = []
    h, w = mask.shape
    ys, xs = np.nonzero(mask)
    for y, x in zip(ys, xs):
        for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
            yy, xx = y + dy, x + dx
            if 0 <= yy < h and 0 <= xx < w and not mask[yy, xx]:
                diffs.append(abs(float(la[y, x]) - float(lb[yy, xx])))
    by, bx = np.nonzero(mask)
    return {"ratio": round(ratio, 2), "edge": round(float(np.mean(diffs)) if diffs else 0.0, 1), "px": int(mask.sum()),
            "subject_L": round(l1, 4), "behind_L": round(l2, 4),
            "box": [int(bx.min()), int(by.min()), int(bx.max()), int(by.max())]}


def main() -> int:
    tag = sys.argv[1] if len(sys.argv) > 1 else "before"
    sheet = "--sheet" in sys.argv
    res: dict = {}
    where: dict = {}
    log = RAW / f"stills_{tag}.txt"
    if log.exists():
        for line in log.read_text(encoding="utf-8").splitlines():
            p = line.split()
            if len(p) == 5:
                where[(p[0], p[2])] = (int(p[3]), int(p[4]))
    for room in ROOMS:
        p = RAW / f"{room}_{tag}.png"
        if not p.exists():
            continue
        a = np.asarray(Image.open(p).convert("RGB"))
        res[room] = {}
        for s in SUBJECTS:
            q = RAW / f"{room}_{tag}_no_{s}.png"
            if not q.exists():
                continue
            box = None
            if (room, s) in where:
                x, y = where[(room, s)]
                bx = BOX[s]
                box = (x + bx[0], y + bx[1], x + bx[2], y + bx[3])
            m = measure(a, np.asarray(Image.open(q).convert("RGB")), box)
            if m:
                res[room][s] = m
        if sheet:
            im = Image.open(p).convert("RGB")
            im.save(OUT / f"{room}_{tag}.png")
            hb = res[room].get("hero", {}).get("box")
            if hb:
                cx, cy = (hb[0] + hb[2]) // 2, (hb[1] + hb[3]) // 2
                x0 = max(0, min(640 - 120, cx - 60))
                y0 = max(0, min(360 - 90, cy - 50))
                crop = im.crop((x0, y0, x0 + 120, y0 + 90))
                crop.resize((360, 270), Image.NEAREST).save(OUT / f"{room}_{tag}_hero3x.png")
    (OUT / f"contrast_{tag}.json").write_text(json.dumps(res, indent=1), encoding="utf-8")
    print(f"{'room':14} {'subject':8} {'ratio':>6} {'edge':>6} {'px':>5}")
    for room, subs in res.items():
        for s, m in subs.items():
            print(f"{room:14} {s:8} {m['ratio']:6.2f} {m['edge']:6.1f} {m['px']:5d}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
