#!/usr/bin/env python3
"""Run 53 lane V: the PAINTED light sources of a Snow room (VISUAL.md 1; the brief's "every painted light source lights the play layer it should").
  python tools/r53v/find_lights.py <room> [--json=<out>]     room = trail | falls | ridge | mountain | join
Reads the room's layout (data/snow/<room>_r38.json) and every chunk's play picture (art/arenas/snow/<room>/play/<chunk id>.png, world x = chunk x0,
y = room top). A painted source = a cluster of warm, bright, saturated texels (hue 15-55 deg, s >= 0.45, v >= 0.55; >= 6 texels in a 12 px cell
neighbourhood). Prints each cluster's world centre, size and colour, and whether a light of the room's data (rd.lights) is within 64 px already.
Unlit clusters are the candidates for data/look_r53/snow/<room>.json "lights" (a host + a light + a reason)."""
import colorsys
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = Path(__file__).resolve().parents[2]


def warm_mask(a: np.ndarray) -> np.ndarray:
    rgb = a[..., :3].astype(np.float32) / 255.0
    mx = rgb.max(-1)
    mn = rgb.min(-1)
    s = np.where(mx > 0, (mx - mn) / np.maximum(mx, 1e-6), 0)
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    h = np.zeros_like(mx)
    d = np.maximum(mx - mn, 1e-6)
    h = np.where(mx == r, ((g - b) / d) % 6, h)
    h = np.where(mx == g, (b - r) / d + 2, h)
    h = np.where(mx == b, (r - g) / d + 4, h)
    h = h * 60.0
    return (a[..., 3] > 127) & (s >= 0.45) & (mx >= 0.55) & (h >= 15) & (h <= 55)


def main() -> None:
    room = sys.argv[1]
    js = next((a.split("=", 1)[1] for a in sys.argv[2:] if a.startswith("--json=")), "")
    rd = json.loads((ROOT / f"data/snow/{room}_r38.json").read_text(encoding="utf-8"))
    top = float(rd.get("top", -360))
    lights = [(float(l["x"]), float(l["y"]), l.get("kind", "")) for l in rd.get("lights", [])]
    found = []
    for c in rd["chunks"]:
        p = ROOT / f"art/arenas/snow/{room}/play/{c['id']}.png"
        if not p.exists():
            continue
        a = np.asarray(Image.open(p).convert("RGBA"))
        m = warm_mask(a)
        if m.sum() == 0:
            continue
        lab, n = ndimage.label(ndimage.binary_dilation(m, iterations=4))
        for i in range(1, n + 1):
            sel = (lab == i) & m
            k = int(sel.sum())
            if k < 6:
                continue
            ys, xs = np.nonzero(sel)
            wx, wy = float(c["x0"]) + xs.mean(), top + ys.mean()
            col = a[sel][:, :3].mean(0)
            near = [l for l in lights if abs(l[0] - wx) <= 64 and abs(l[1] - wy) <= 64]
            found.append({"chunk": c["id"], "x": round(wx), "y": round(wy), "w": int(xs.max() - xs.min() + 1), "h": int(ys.max() - ys.min() + 1),
                          "texels": k, "colour": "%02x%02x%02x" % tuple(int(v) for v in col), "lit_by": near[0][2] if near else ""})
    for f in found:
        print(f"{f['chunk']:18s} x={f['x']:6d} y={f['y']:6d} {f['w']:3d}x{f['h']:<3d} texels={f['texels']:4d} #{f['colour']} {'LIT by ' + f['lit_by'] if f['lit_by'] else 'UNLIT'}")
    print(f"{room}: {len(found)} painted warm clusters, {sum(1 for f in found if not f['lit_by'])} unlit; data lights {len(lights)}")
    if js:
        Path(js).write_text(json.dumps(found, indent=1), encoding="utf-8", newline="\n")


if __name__ == "__main__":
    main()
