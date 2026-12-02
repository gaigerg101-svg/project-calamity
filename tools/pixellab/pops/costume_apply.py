#!/usr/bin/env python3
"""costume_apply: puts a PixelLab outfit-transfer result back on the clip drawings WITHOUT changing a single silhouette pixel (Run 10 lane A).

    python -I tools/pixellab/pops/costume_apply.py <batch> <job_id> [--install]

1. downloads the result frames (no-auth URL) to assets/wip/hero_pixellab/r10/costume/<batch>/out_NN.png (skipped if there);
2. per drawing: finds the shift (+-3 px) that best overlaps the result with the original, then recolours ONLY the original's opaque pixels with
   the result's colour there, snapped (OKLab) onto the idle's colours + the drawing's own colours. Alpha, outline shape, the hand sockets,
   the sword sockets and the planted boots stay exactly as they were;
3. writes the repaired strip to assets/wip/hero_pixellab/r10/costume/strips/<clip>.png (the original strip with the drawings replaced; a strip
   already there is the base, so batches add up); --install copies it over assets/approved/hero_pl/<clip>.png (originals kept in .../orig/).
"""
from __future__ import annotations

import json
import shutil
import sys
import urllib.request
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
import clip_measure as cm  # noqa: E402
import pl_common as pc  # noqa: E402

BASE = cm.ROOT / "assets" / "wip" / "hero_pixellab" / "r10" / "costume"


def fetch(job: str, n: int, d: Path) -> list[np.ndarray]:
    out = []
    for i in range(n):
        p = d / f"out_{i:02d}.png"
        if not p.exists():
            url = f"https://api.pixellab.ai/mcp/images/{job}/download?index={i}"
            req = urllib.request.Request(url, headers={"User-Agent": "calamity-tools"})
            with urllib.request.urlopen(req, timeout=60) as r:
                p.write_bytes(r.read())
        out.append(np.array(Image.open(p).convert("RGBA")))
    return out


def best_shift(a: np.ndarray, b: np.ndarray) -> tuple[int, int]:
    ma = a[..., 3] > 127
    best, bs = -1.0, (0, 0)
    for dy in range(-3, 4):
        for dx in range(-3, 4):
            mb = np.roll(np.roll(b[..., 3] > 127, dy, 0), dx, 1)
            v = (ma & mb).sum() / max((ma | mb).sum(), 1)
            if v > best:
                best, bs = v, (dx, dy)
    return bs


def recolour(orig: np.ndarray, res: np.ndarray, allowed: np.ndarray) -> np.ndarray:
    out = orig.copy()
    op = orig[..., 3] > 127
    rop = res[..., 3] > 127
    lab_allowed = pc.srgb_to_oklab(allowed.astype(np.float64))
    ys, xs = np.nonzero(op & rop)
    if len(xs):
        cols = res[ys, xs, :3].astype(np.float64)
        lab = pc.srgb_to_oklab(cols)
        dist = ((lab[:, None, :] - lab_allowed[None, :, :]) ** 2).sum(-1)
        pick = dist.argmin(1)
        out[ys, xs, :3] = allowed[pick]
        # the cloth ramp (night / dusk / slate) gets the idle's mix, by rank of the result's lightness: PixelLab returns the coat and
        # trousers a step darker than the idle (54% night vs 30%), which reads as a different, navy costume
        ramp = [pc.hex_to_rgb(h) for h in CLOTH_RAMP]
        is_cloth = np.array([tuple(int(v) for v in allowed[k]) in ramp for k in pick])
        if is_cloth.sum() > 10:
            L = lab[is_cloth, 0]
            order = np.argsort(L, kind="stable")
            share = np.array(CLOTH_SHARE) / sum(CLOTH_SHARE)
            cuts = np.round(np.cumsum(share) * len(order)).astype(int)
            new = np.zeros(len(order), dtype=int)
            lo = 0
            for k, c in enumerate(cuts):
                new[order[lo:c]] = k
                lo = c
            cy, cx = ys[is_cloth], xs[is_cloth]
            out[cy, cx, :3] = np.array(ramp, dtype=np.uint8)[new]
    return out


CLOTH_RAMP = ("#23202b", "#2e2742", "#4a4e5c")  # darkest to lightest, as the idle key uses them
CLOTH_SHARE = (30.0, 17.0, 34.7)  # % of the idle's body pixels on each


def main() -> int:
    batch, job = sys.argv[1], sys.argv[2]
    install = "--install" in sys.argv
    d = BASE / batch
    items = json.loads((d / "batch.json").read_text(encoding="utf-8"))["items"]
    res = fetch(job, len(items), d)
    idle = np.array(Image.open(cm.STRIPS / "idle.png").convert("RGBA"))
    idle_cols = {tuple(int(v) for v in p) for p in idle[idle[..., 3] > 127][:, :3]}
    strips: dict[str, np.ndarray] = {}
    infos: dict[str, dict] = {}
    ic = cm.idle_colours()
    (BASE / "strips").mkdir(parents=True, exist_ok=True)
    for it, r in zip(items, res):
        clip = it["clip"]
        if clip not in strips:
            staged = BASE / "strips" / f"{clip}.png"
            src = staged if staged.exists() else cm.STRIPS / f"{clip}.png"
            strips[clip] = np.array(Image.open(src).convert("RGBA"))
            infos[clip] = json.loads((cm.CLIPS / f"{clip}.json").read_text(encoding="utf-8"))
        cw, ch = infos[clip]["cell"]
        i = it["i"]
        orig_cell = np.array(Image.open(cm.STRIPS / f"{clip}.png").convert("RGBA"))[:ch, i * cw:(i + 1) * cw]
        inp = np.array(Image.open(d / it["file"]).convert("RGBA"))
        dx, dy = best_shift(inp, r)
        r2 = np.roll(np.roll(r, dy, 0), dx, 1)
        own = {tuple(int(v) for v in p) for p in orig_cell[orig_cell[..., 3] > 127][:, :3]}
        allowed = np.array(sorted(idle_cols), dtype=np.uint8)  # the idle's colours only: the purple gown colours go
        fixed = recolour(inp, r2, allowed)
        # back into the clip cell at the crop origin
        cell = orig_cell.copy()
        ox, oy = it["ox"], it["oy"]
        for y in range(64):
            for x in range(64):
                cy, cx = y + oy, x + ox
                if 0 <= cy < ch and 0 <= cx < cw and fixed[y, x, 3] > 127:
                    cell[cy, cx] = fixed[y, x]
        assert ((cell[..., 3] > 127) == (orig_cell[..., 3] > 127)).all()
        strips[clip][:ch, i * cw:(i + 1) * cw] = cell
        a = cm.measure(orig_cell, tuple(infos[clip]["anchor"]), ic)
        b = cm.measure(cell, tuple(infos[clip]["anchor"]), ic)
        print(f"{clip} d{i} shift ({dx},{dy}) leather {a['leather']}->{b['leather']} trim {a['trim']}->{b['trim']} alien {a['alien']}->{b['alien']}")
    for clip, s in strips.items():
        p = BASE / "strips" / f"{clip}.png"
        Image.fromarray(s).save(p)
        if install:
            o = BASE / "orig"
            o.mkdir(exist_ok=True)
            if not (o / f"{clip}.png").exists():
                shutil.copy(cm.STRIPS / f"{clip}.png", o / f"{clip}.png")
            shutil.copy(p, cm.STRIPS / f"{clip}.png")
            print("installed", clip)
    return 0


if __name__ == "__main__":
    sys.exit(main())
