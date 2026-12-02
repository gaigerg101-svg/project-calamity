"""Run 63 A (A1, WORLD > R63 LIGHT): the hero's light sheet and contrast numbers from tools/r63a/light_shots.gd's stills.

python tools/r63a/light_sheet.py <raw dir> <tag> [<tag2>]
  -> <raw dir>/../light_<tag>.png (1x) and light_<tag>_3x.png; with <tag2>: light_<tag>_vs_<tag2>.png (tag above, tag2 below, 1x crops + 3x hero)
  -> prints one line per beat: LIGHT <tag> <beat> hero_rgb=.. bg_rgb=.. L_hero L_bg ratio edge_dL  (the numbers for the before / after table)

The hero's pixels are the exact difference between <tag>_<beat>.png (him) and <tag>_<beat>_nohero.png (him hidden a frame later) inside a
box round his feet (from the probe's R63A_HERO line, re-found here as the biggest changed blob near the box centre). All stills are sRGB.
Numbers: L = relative luminance (WCAG, sRGB decoded); ratio = (Lmax + 0.05) / (Lmin + 0.05) of the medians of his pixels and of the pixels
behind him (the no-hero still, same pixels); edge_dL = the mean |L(him) - L(behind)| over his pixels: how far he stands off what is behind
him, pixel by pixel (the readability number; the bar is in docs/goal63/ITER_A.md).
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
BEATS = ["t59_02", "forest_shrine", "deep_mid", "snow_s2", "wasteland_w2", "wasteland_approach", "cairnspire_r59",
         "sapheart", "snow_boss49", "wasteland_r57_trench", "cairnspire_r59_hall"]
NAMES = {"t59_02": "HOME: THE YARD", "forest_shrine": "ICHOR FOREST", "deep_mid": "THE DEEP", "snow_s2": "THE SNOW",
         "wasteland_w2": "WASTELAND DAY", "wasteland_approach": "WASTELAND DUSK", "cairnspire_r59": "CAIRNSPIRE",
         "sapheart": "ARENA: ROT SERPENT", "snow_boss49": "ARENA: RIMEFANG", "wasteland_r57_trench": "ARENA: PROCESSION",
         "cairnspire_r59_hall": "ARENA: HEADMASTER"}
LABEL_FONT = ImageFont.truetype(str(ROOT / "assets/approved/fonts/m6x11.ttf"), 16)
BG = (11, 9, 18)
FG = (248, 242, 224)
CROP = (200, 120)
HBOX = (48, 64)


def lum(rgb: np.ndarray) -> np.ndarray:
    c = rgb.astype(np.float64) / 255.0
    c = np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
    return 0.2126 * c[..., 0] + 0.7152 * c[..., 1] + 0.0722 * c[..., 2]


def hero_mask(a: np.ndarray, b: np.ndarray, at: tuple[int, int]) -> tuple[np.ndarray, tuple[int, int]]:
    d = np.abs(a.astype(np.int32) - b.astype(np.int32)).max(axis=2) > 10
    cx, cy = at  # his feet on screen (the probe's json)
    m = np.zeros_like(d)
    x0, x1 = max(0, cx - 28), min(640, cx + 28)
    y0, y1 = max(0, cy - 70), min(360, cy + 3)
    m[y0:y1, x0:x1] = d[y0:y1, x0:x1]
    return m, (cx, cy)


def measure(raw: Path, tag: str, beat: str) -> dict:
    pa = raw / f"{tag}_{beat}.png"
    pb = raw / f"{tag}_{beat}_nohero.png"
    if not pa.exists() or not pb.exists():
        return {}
    a = np.asarray(Image.open(pa).convert("RGB"))
    b = np.asarray(Image.open(pb).convert("RGB"))
    pj = raw / f"{tag}_{beat}.json"
    at = (320, 300)
    if pj.exists():
        j = json.loads(pj.read_text())
        at = (int(j["x"]), int(j["y"]))
    m, (cx, cy) = hero_mask(a, b, at)
    pc = raw / f"{tag}_{beat}_again.png"
    if pc.exists():  # the world that moved between two stills with him (a boss) is not him
        c2 = np.asarray(Image.open(pc).convert("RGB"))
        m = m & (np.abs(a.astype(np.int32) - c2.astype(np.int32)).max(axis=2) <= 10)
    n = int(m.sum())
    if n < 40:
        return {"beat": beat, "n": n, "cx": cx, "cy": cy, "a": a}
    la = lum(a)[m]
    lb = lum(b)[m]
    hh, hb = float(np.median(la)), float(np.median(lb))
    ratio = (max(hh, hb) + 0.05) / (min(hh, hb) + 0.05)
    return {"beat": beat, "n": n, "cx": cx, "cy": cy, "a": a,
            "hero_rgb": tuple(int(v) for v in a[m].mean(axis=0)), "bg_rgb": tuple(int(v) for v in b[m].mean(axis=0)),
            "L_hero": hh, "L_bg": hb, "ratio": ratio, "edge_dL": float(np.mean(np.abs(la - lb)))}


def crop_at(a: np.ndarray, cx: int, cy: int, w: int, h: int, foot: float) -> Image.Image:
    x0 = int(min(max(0, cx - w // 2), 640 - w))
    y0 = int(min(max(0, cy - int(h * foot)), 360 - h))
    return Image.fromarray(a[y0:y0 + h, x0:x0 + w])


def label(img: Image.Image, xy: tuple[int, int], s: str) -> None:
    d = ImageDraw.Draw(img)
    d.fontmode = "1"
    d.text(xy, s, font=LABEL_FONT, fill=FG)


def tile(r: dict, tag: str) -> Image.Image:
    cw, ch = CROP
    hw, hh = HBOX
    t = Image.new("RGB", (max(cw, hw * 3), ch + hh * 3 + 38), BG)
    if "a" not in r:
        label(t, (4, 4), "missing")
        return t
    a = r["a"]
    t.paste(crop_at(a, r["cx"], r["cy"], cw, ch, 0.8), (0, 0))
    t.paste(crop_at(a, r["cx"], r["cy"], hw, hh, 0.95).resize((hw * 3, hh * 3), Image.NEAREST), ((t.width - hw * 3) // 2, ch + 2))
    s = f"{NAMES.get(r['beat'], r['beat'])} [{tag}]"
    label(t, (2, ch + hh * 3 + 3), s)
    if "ratio" in r:
        label(t, (2, ch + hh * 3 + 19), f"ratio {r['ratio']:.2f}  dL {r['edge_dL']:.3f}")
    return t


def main() -> None:
    raw = Path(sys.argv[1])
    tags = sys.argv[2:]
    rows = []
    for tag in tags:
        res = []
        for beat in BEATS:
            r = measure(raw, tag, beat)
            if not r:
                continue
            r["beat"] = beat
            res.append(r)
            if "ratio" in r:
                print(f"LIGHT {tag} {beat} n={r['n']} hero_rgb={r['hero_rgb']} bg_rgb={r['bg_rgb']} L_hero={r['L_hero']:.3f} "
                      f"L_bg={r['L_bg']:.3f} ratio={r['ratio']:.2f} edge_dL={r['edge_dL']:.3f}")
            else:
                print(f"LIGHT {tag} {beat} n={r.get('n')} (no hero found)")
        rows.append((tag, res))
    tiles = [[tile(r, tag) for r in res] for tag, res in rows]
    if not tiles or not tiles[0]:
        return
    tw, th = tiles[0][0].size
    per = 6
    nb = len(tiles[0])
    blocks = (nb + per - 1) // per
    sheet = Image.new("RGB", (per * (tw + 6), blocks * len(tiles) * (th + 6) + blocks * 10), BG)
    y = 0
    for bi in range(blocks):
        for ti in range(len(tiles)):
            for k in range(per):
                j = bi * per + k
                if j < len(tiles[ti]):
                    sheet.paste(tiles[ti][j], (k * (tw + 6), y))
            y += th + 6
        y += 10
    name = "light_" + "_vs_".join(tags) + ".png"
    out = raw.parent / name
    sheet.save(out)
    print("wrote", out, sheet.size)


if __name__ == "__main__":
    main()
