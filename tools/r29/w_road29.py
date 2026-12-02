"""Run 29 W item 3: the road's sticker props (the signpost/notice board, the barrow, the woodpile) recoloured to the painting's dusk light,
as the Forest's (tools/r29/w_props29.py): each prop's own pixels found again by replaying Run 28's paste (tools/r28/w_road.py: crop,
the dusk tint, the signpost's sheet fill), then their luma and saturation brought to <= 1.15x the 24 px of painting around them (the
road's far + play pictures composited, as on screen), a 3 px contact shadow under each. Writes art/arenas/road/play_r29.png.
  python tools/r29/w_road29.py
"""
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import binary_fill_holes

ROOT = Path(__file__).resolve().parents[2]
GEN = ROOT / "art" / "wip" / "r28w" / "gen"
A = ROOT / "art" / "arenas" / "road"
FLOOR = 320
TARGET = 1.15
PLAN = [("town_props_1", 120, "signpost"), ("town_props_7", 230, "barrow"), ("town_props_15", 330, "woodpile")]


def piece(name: str, pid: str) -> np.ndarray:
    im = np.asarray(Image.open(GEN / f"{name}.png").convert("RGBA")).astype(np.float32).copy()
    im[..., 3] = np.where(im[..., 3] >= 128, 255, 0)
    ys, xs = np.nonzero(im[..., 3])
    im = im[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    im[..., :3] = im[..., :3] * np.array([0.62, 0.64, 0.82], dtype=np.float32) + np.array([4, 6, 16], dtype=np.float32)
    if pid == "signpost":
        f = im[..., :3]
        lum = 0.2126 * f[..., 0] + 0.7152 * f[..., 1] + 0.0722 * f[..., 2]
        pale = lum > 110
        sheet = binary_fill_holes(pale)
        if pale.any():
            im[sheet & ~pale & (im[..., 3] > 0), :3] = f[pale].mean(axis=0)
    return im


def luma(a: np.ndarray) -> np.ndarray:
    return 0.299 * a[..., 0] + 0.587 * a[..., 1] + 0.114 * a[..., 2]


def sat(a: np.ndarray) -> np.ndarray:
    mx, mn = a.max(axis=-1), a.min(axis=-1)
    return np.where(mx > 0, (mx - mn) / np.maximum(mx, 1), 0.0)


def main() -> None:
    play = np.array(Image.open(A / "play.png").convert("RGBA"))
    far = Image.open(A / "far.png").convert("RGBA")
    screen = Image.new("RGBA", (play.shape[1], play.shape[0]), (0, 0, 0, 255))
    screen.alpha_composite(far, (0, 0))
    screen.alpha_composite(Image.fromarray(play))
    scr = np.asarray(screen.convert("RGB")).astype(np.float32)
    out = []
    for name, x, pid in PLAN:
        p = piece(name, pid)
        h, w = p.shape[:2]
        y0 = FLOOR - h
        sub = play[y0:FLOOR, x:x + w]
        q = np.clip(np.round(p[..., :3]), 0, 255).astype(np.int32)
        mine = (p[..., 3] > 0) & (np.abs(sub[..., :3].astype(np.int32) - q).max(axis=-1) <= 4) & (sub[..., 3] > 0)
        px = scr[y0:FLOOR, x:x + w][mine]
        pad = 24
        ring = scr[max(0, y0 - pad):FLOOR + pad, max(0, x - pad):x + w + pad].copy()
        keep = np.ones(ring.shape[:2], dtype=bool)
        keep[y0 - max(0, y0 - pad):y0 - max(0, y0 - pad) + h, x - max(0, x - pad):x - max(0, x - pad) + w] = False
        bg = ring[keep]
        rl = float(luma(px).mean()) / max(float(luma(bg).mean()), 1.0)
        rs = float(sat(px).mean()) / max(float(sat(bg).mean()), 0.02)
        kl = max(0.5, min(1.0, TARGET / rl)) if rl > TARGET else 1.0
        ks = max(0.35, min(1.0, TARGET / rs)) if rs > TARGET else 1.0
        rgb = sub[..., :3][mine].astype(np.float32)
        lm = luma(rgb)[:, None]
        rgb = (lm + (rgb - lm) * ks) * kl
        sub[..., :3][mine] = np.clip(np.round(rgb), 0, 255).astype(np.uint8)
        for xx in range(x - 2, x + w + 2):  # a deeper contact shadow (Run 28's was 2 rows x0.5): 3 rows, darkest under the middle
            for k, f in ((0, 0.55), (1, 0.62), (2, 0.8)):
                if 0 <= xx < play.shape[1] and play[FLOOR + k, xx, 3] > 0:
                    play[FLOOR + k, xx, :3] = np.round(play[FLOOR + k, xx, :3] * f).astype(np.uint8)
        out.append(f"{pid}: luma {rl:.2f}x -> x{kl:.2f}, sat {rs:.2f}x -> x{ks:.2f} ({int(mine.sum())} px)")
    Image.fromarray(play).save(A / "play_r29.png")
    print("W ROAD29\n  " + "\n  ".join(out))


if __name__ == "__main__":
    main()
