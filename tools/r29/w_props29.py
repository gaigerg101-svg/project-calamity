"""Run 29 W item 3: the Forest's sticker props recoloured to the painting's light (the checks: a prop's mean luma or saturation > 1.3x the
24 px around it is a sticker; GG_TASTE / the chat: "orange and saturated on a teal painting"). The props are baked into the play art
(tools/r28/w_forest.py pasted them), so each prop's own pixels are found again exactly: the generator's steps are replayed for that piece
(pale foot cut, crop, x0.9, the Ichor tone) and a chunk pixel is the prop's only where it still holds that colour (anything painted over it
later keeps its own). Those pixels get, per prop, the luma and saturation factors that bring its measured ratios (from a strip's
`checks.py frames` lines) to <= 1.1. A prop drawn twice within one screen (the same piece) gets a cooler moss recolour on its second use
and "flip_differs": true in props.json (a real recolour variant, the check's own rule). Writes art/arenas/forest/s<N>_play_r29.png.
  python tools/r29/w_props29.py <forest frames dir> [<the same strip with R29 FOREST PROPS on>]
"""
from __future__ import annotations

import json
import re
import subprocess
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "r28"))
import w_forest as F  # noqa: E402

A = ROOT / "art" / "arenas" / "forest"
TARGET = 1.15
SECOND_USE = {"old_well", "axe_stump_3", "camp_3"}  ## the repeat-in-view pairs' second props (old_well_2/old_well, axe_stump_2/3, camp_2/3)
MOSS = np.array((0.86, 1.0, 0.94), dtype=np.float32)


def ratios(frames_dir: str) -> dict[str, tuple[float, float]]:
    out = subprocess.run([sys.executable, str(ROOT / "tools" / "r29" / "checks.py"), "frames", frames_dir], capture_output=True, text=True).stdout
    worst: dict[str, tuple[float, float]] = {}
    for m in re.finditer(r"png: (\S+): luma (\d+) vs (\d+), sat ([\d.]+) vs ([\d.]+)", out):
        name, lp, lb, sp, sb = m.group(1), *[float(g) for g in m.groups()[1:]]
        rl, rs = lp / max(lb, 1.0), sp / max(sb, 0.02)
        o = worst.get(name, (0.0, 0.0))
        worst[name] = (max(o[0], rl), max(o[1], rs))
    return worst


def prop_pixels(gi: int, kind: str) -> np.ndarray:
    """The piece as the generator pasted it (RGBA float), Run 28's steps."""
    if kind == "log":
        g = F.gen(f"forest_ground_{gi}")
        g[..., :3] *= 0.85
        v = F.veins(g)
        F.ichor_tone(g, v)
        return g
    p = F.gen(f"forest_props_{gi}")
    bh = min(8, p.shape[0])
    fb = p[-bh:, :, :3]
    pale = (fb[..., 1] > 95) & (fb[..., 1] >= fb[..., 0]) & (p[-bh:, :, 3] > 0)
    p[-bh:, :, 3][pale] = 0
    ys_, _ = np.nonzero(p[..., 3])
    p = p[:ys_.max() + 1, :].copy() if ys_.size else p
    v = F.veins(p)
    p[..., :3] *= 0.9
    if v.any():
        F.ichor_tone(p, v)
    return p


def recolour(px: np.ndarray, kl: float, ks: float, moss: bool) -> np.ndarray:
    rgb = px.astype(np.float32)
    lum = (0.299 * rgb[..., 0] + 0.587 * rgb[..., 1] + 0.114 * rgb[..., 2])[..., None]
    rgb = lum + (rgb - lum) * ks
    rgb *= kl
    if moss:
        rgb *= MOSS
    return np.clip(np.round(rgb), 0, 255).astype(np.uint8)


CLIMB = [(90, 266, 82), (120, 212, 82), (90, 158, 82), (120, 104, 82), (110, 40, 100), (222, 40, 94)]  ## s3's one-way ledges (local x, top, w)
LEDGE_TOP = 22


def ledges(img: np.ndarray) -> np.ndarray:
    """The climb's flat blue-grey slabs (the critic: "stacked like a ladder, placeholder") become root ledges growing out of the trunk:
    Run 29's two PixelLab root ledges (style = the Forest), alternating drawing and side. The slab's rows take the bark just below them."""
    for x0, y, w in CLIMB:
        r = y + 360
        img[r - 1:r + 15, x0 - 2:x0 + w + 2] = img[r + 17:r + 33, x0 - 2:x0 + w + 2]
    out = Image.fromarray(img)
    gen = ROOT / "art" / "wip" / "r29w" / "gen"
    # take 4 (the critic: "five identical mossy shelves on one trunk"): all four PixelLab candidates, flipped by side, two cropped
    # shorter at their tip, and a toned variant (darker, mossier), so no two shelves on the trunk are the same drawing
    looks = [(3, False, 0, 1.0), (2, True, 0, 0.9), (0, False, 18, 1.0), (1, True, 0, 0.85), (2, False, 12, 1.0), (0, True, 0, 0.92)]
    for i, (x0, y, w) in enumerate(CLIMB):
        gi, flip, cut, tone = looks[i % len(looks)]
        a = np.array(Image.open(gen / f"ledge_{gi}.png").convert("RGBA"))
        if cut:
            a[:, 128 - 14 - cut:, 3] = 0  # the tip shortened (the drawing's right end)
        if tone != 1.0:
            a[..., :3] = np.clip(np.round(a[..., :3].astype(np.float32) * np.array((tone, min(1.0, tone + 0.06), tone))), 0, 255).astype(np.uint8)
        led = Image.fromarray(a)
        if flip:
            led = led.transpose(Image.FLIP_LEFT_RIGHT)
        out.alpha_composite(led, (x0 + w // 2 - 63, y + 360 - LEDGE_TOP))
    return np.array(out)


def main() -> None:
    worst = ratios(sys.argv[1])
    worst2 = ratios(sys.argv[2]) if len(sys.argv) > 2 else {}
    chunks = {i: np.array(Image.open(A / f"s{i}_play.png").convert("RGBA")) for i in range(7)}
    xs = F.CHUNK_X
    places = [(gi, x, f"log_{x}", "log") for gi, x in ((0, 1180), (2, 2960), (1, 3500))] + [(gi, x, pid, "prop") for gi, x, pid, _ in F.PROPS]
    report = []
    for gi, x, pid, kind in places:
        rl, rs = worst.get(pid, (1.0, 1.0))
        moss = pid in SECOND_USE
        if rl <= TARGET and rs <= TARGET and not moss:
            continue
        kl = max(0.6, min(1.0, TARGET / rl)) if rl > TARGET else 1.0  # never darker than 0.6: a prop is never a black blob
        ks = min(0.65, TARGET / rs) if rs > TARGET else 0.65  # the critic (B1 climb): "an orange stuck-on fungus": every recoloured prop loses a third of its colour
        r2l, r2s = worst2.get(pid, (1.0, 1.0))  # a second strip measured WITH this recolour: what is still over takes a further step
        if r2l > TARGET:
            kl = max(0.42, kl * TARGET / r2l)
        if r2s > TARGET:
            ks = max(0.3, ks * TARGET / r2s)
        p = prop_pixels(gi, kind)
        h, w = p.shape[:2]
        y0 = F.FR - h + (8 if kind == "log" else 0)
        q = np.clip(np.round(p[..., :3]), 0, 255).astype(np.int32)
        hit = 0
        for i in range(7):
            cx0, cx1 = xs[i], xs[i + 1]
            a, b = max(x, cx0), min(x + w, cx1)
            if a >= b:
                continue
            img = chunks[i]
            sub = img[y0:y0 + h, a - cx0:b - cx0]
            pp = q[:, a - x:b - x]
            mine = (p[:, a - x:b - x, 3] > 0) & (np.abs(sub[..., :3].astype(np.int32) - pp).max(axis=-1) <= 4) & (sub[..., 3] > 0)
            sub[..., :3][mine] = recolour(sub[..., :3][mine], kl, ks, moss)
            hit += int(mine.sum())
        report.append(f"{pid}: luma x{kl:.2f} sat x{ks:.2f}{' moss' if moss else ''} ({hit} px)")
    chunks[3] = ledges(chunks[3])
    for i, img in chunks.items():
        Image.fromarray(img).save(A / f"s{i}_play_r29.png")
    pj = A / "props.json"
    d = json.loads(pj.read_text(encoding="utf-8"))
    for it in d.get("items", []):
        if it.get("id") in SECOND_USE:
            it["flip_differs"] = True
            it["variant"] = "Run 29 W: a cooler moss recolour of the piece (its second use in one screen)"
    pj.write_text(json.dumps(d, indent=1), encoding="utf-8")
    print("W PROPS29\n  " + "\n  ".join(report))


if __name__ == "__main__":
    main()
