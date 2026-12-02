"""Run 45 lane B (GG, 22 Nov: "boss roll animation or trail looks bad"): the ROLL as real drawings, not one rotated still.

python tools/r45b/pack_roll.py   -> assets/bosses/rimefang_r45/roll.png (15 cells of 224 x 200) + roll.json, and the _red / _gold variants (tools/r45b/recolour_clip.py roll)

Frames (the takes of PixelLab `animate_with_skeleton_v3` on the rig, assets/bosses/rimefang_r45/src/takes/roll_a (authored skeleton: the curl, the clean balls, the landing), roll_w and roll_w2 (written by the model: the tumble where the body
really turns, the belly, the back, the tail and the limbs swapping sides)):
  0-2   CURL IN, from the stand: the crouch, the tuck, the ball on the floor      (feet on the cell's ground line)
  3-10  TUMBLE, 8 drawings: a tight ball, then the body sprawled belly up / on its back / tail swinging, then a ball again ... (each centred on the ball's centre: the cell's middle)
  11-14 UNCURL AND LAND: the ball loosening, the crouch, up on four paws, the stand (feet on the ground line)
Every frame is snapped to art/palette.json (alpha 0 / 255), stray islands under 5 px removed.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "r20"))
sys.path.insert(0, str(ROOT / "tools" / "r45b"))
from anim_compare import ship  # noqa: E402
from bake_rot import rotate  # noqa: E402

T = ROOT / "assets/bosses/rimefang_r45/src/takes"
OUT = ROOT / "assets/bosses/rimefang_r45"
CELL_W, CELL_H = 224, 200
WIN = (16, 40, 240, 240)  # the window of the 240 canvas (feet at 235) that pack_clip.py uses
BALL_CY = 100  # the tumble drawings are centred on the cell's middle (112, 100)

# (take, frame, kind): kind g = ground-anchored (feet at the floor line), c = centred on the body's mass, r<deg> = the CURLED LEOPARD (roll_a f1: head tucked, spine crystals out of the curl, a paw and the tail wrapped round)
# turned by <deg> and centred on its mass (the tight balls of the tumble, four turns of one drawing, a quarter turn apart) / rg<deg> = the same turned, sitting on the floor line.
# GG, 22 Nov (lead's note on head 6): the first tight balls were smooth smudged discs with a swirl (a planet / a bubble, no leopard in them); these are the leopard itself, curled.
SEQ = [
    ("roll_a", 0, "g"), ("roll_a", 1, "g"), ("roll_a", 1, "rg24"),
    ("roll_a", 1, "r35"), ("roll_w", 3, "c"), ("roll_a", 1, "r125"), ("roll_w", 6, "c"), ("roll_a", 1, "r215"), ("roll_w", 7, "c"), ("roll_a", 1, "r305"), ("roll_w2", 3, "c"),
    ("roll_a", 1, "g"), ("roll_a", 11, "g"), ("roll_a", 12, "g"), ("roll_a", 13, "g"),
]


def despeckle(a: np.ndarray, min_px: int = 5) -> np.ndarray:
    """Drop connected islands of fewer than min_px opaque pixels (the noise round a written frame's edge)."""
    al = a[..., 3] > 0
    seen = np.zeros_like(al)
    h, w = al.shape
    for y in range(h):
        for x in range(w):
            if al[y, x] and not seen[y, x]:
                stack = [(x, y)]
                seen[y, x] = True
                pts = []
                while stack:
                    cx, cy = stack.pop()
                    pts.append((cx, cy))
                    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (-1, -1), (1, -1), (-1, 1)):
                        nx, ny = cx + dx, cy + dy
                        if 0 <= nx < w and 0 <= ny < h and al[ny, nx] and not seen[ny, nx]:
                            seen[ny, nx] = True
                            stack.append((nx, ny))
                if len(pts) < min_px:
                    for px, py in pts:
                        a[py, px, 3] = 0
    return a


def mode_clean(a: np.ndarray) -> np.ndarray:
    """A written frame is soft: a pixel whose colour no neighbour shares takes the commonest colour round it (one pass), so shapes read as clusters, not noise."""
    out = a.copy()
    h, w = a.shape[:2]
    for y in range(1, h - 1):
        for x in range(1, w - 1):
            if a[y, x, 3] == 0:
                continue
            win = a[y - 1:y + 2, x - 1:x + 2].reshape(-1, 4)
            win = win[win[:, 3] > 0]
            cols, counts = np.unique(win[:, :3], axis=0, return_counts=True)
            own = int(counts[(cols == a[y, x, :3]).all(axis=1)][0])
            if own == 1 and len(counts) > 1 and counts.max() >= 3:
                out[y, x, :3] = cols[int(counts.argmax())]
    return out


def outline(a: np.ndarray, rgb: tuple[int, int, int]) -> np.ndarray:
    """A one-pixel dark outline round the silhouette (the drawn frames have one; the written ones bleed soft into the background)."""
    out = a.copy()
    al = a[..., 3] > 0
    h, w = al.shape
    for y in range(1, h - 1):
        for x in range(1, w - 1):
            if not al[y, x] and (al[y - 1, x] or al[y + 1, x] or al[y, x - 1] or al[y, x + 1]):
                out[y, x] = (rgb[0], rgb[1], rgb[2], 255)
    return out


def clean_palette(n: int = 16) -> np.ndarray:
    """The commonest colours of the CLEAN drawings (crouch, tuck, the landing: crisp, outlined): the set a written frame is pushed onto."""
    from collections import Counter
    cnt: Counter = Counter()
    for k in (0, 1, 11, 12, 13):
        a = ship(Image.open(T / "roll_a" / f"f{k}.png").convert("RGBA"))[0]
        m = a[..., 3] > 0
        for rgb in map(tuple, a[m][:, :3]):
            cnt[rgb] += 1
    return np.array([c for c, _ in cnt.most_common(n)], dtype=np.int32)


def snap_hard(a: np.ndarray, pal: np.ndarray) -> np.ndarray:
    """Every opaque pixel to the nearest of the clean palette (perceptual weights): the soft gradients of a written frame fall into a few flat bands."""
    out = a.copy()
    m = a[..., 3] > 0
    px = a[m][:, :3].astype(np.int32)
    w = np.array([2.0, 4.0, 3.0])
    d = (((px[:, None, :] - pal[None, :, :]) ** 2) * w).sum(axis=2)
    out[m, :3] = pal[d.argmin(axis=1)].astype(np.uint8)
    return out


def paste_ground(arr: np.ndarray, ref: np.ndarray) -> np.ndarray:
    """Put a drawing on a 256 x 176 take canvas so its lowest pixel and its middle sit where `ref`'s do (the floor line the g frames share)."""
    ys, xs = np.where(arr[..., 3] > 0)
    ry, rx = np.where(ref[..., 3] > 0)
    box = arr[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    h, w = box.shape[:2]
    ox = int(round((rx.min() + rx.max()) / 2 - w / 2))
    oy = int(ry.max() + 1 - h)
    out = np.zeros((176, 256, 4), np.uint8)
    out[oy:oy + h, ox:ox + w] = box
    return out


def main() -> None:
    f1 = ship(Image.open(T / "roll_a" / "f1.png").convert("RGBA"))[0]
    ys0, xs0 = np.where(f1[..., 3] > 0)
    ring = [tuple(int(v) for v in f1[y, x, :3]) for y, x in zip(ys0, xs0) if (f1[y - 1, x, 3] == 0 or f1[y + 1, x, 3] == 0 or f1[y, x - 1, 3] == 0 or f1[y, x + 1, 3] == 0)]
    from collections import Counter
    outline_rgb = Counter(ring).most_common(1)[0][0]
    pal = clean_palette()
    print("outline colour", outline_rgb, "palette", len(pal))
    cells = []
    notes = []
    for take, n, kind in SEQ:
        im = Image.open(T / take / f"f{n}.png").convert("RGBA")
        arr = despeckle(ship(im)[0].copy())
        if kind.startswith("r"):
            deg = float(kind.lstrip("rg"))
            arr = despeckle(rotate(f1, deg, (192, 192)))
            if kind.startswith("rg"):
                arr = paste_ground(arr, f1)
        elif take != "roll_a":
            arr = snap_hard(arr, pal)
            arr = mode_clean(mode_clean(arr))
            arr = despeckle(arr)
            arr = outline(arr, outline_rgb)
        if kind == "g" or kind.startswith("rg"):
            full = Image.new("RGBA", (256, 240), (0, 0, 0, 0))
            full.alpha_composite(Image.fromarray(arr), (0, 235 - 147))
            win = np.array(full)[WIN[1]:WIN[3], WIN[0]:WIN[2]]
        else:
            ys, xs = np.where(arr[..., 3] > 0)
            box = arr[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
            h, w = box.shape[:2]
            if h > CELL_H or w > CELL_W:
                notes.append(f"{take} f{n}: {w}x{h} > the cell: cropped")
            # centre on the body's MASS (the mean of its pixels), not the box (a tail flung up would drag the whole drawing down), then keep its lowest pixel no deeper than 5 px under the floor
            cx, cy = float(xs.mean() - xs.min()), float(ys.mean() - ys.min())
            ox, oy = int(round(CELL_W // 2 - cx)), int(round(BALL_CY - cy))
            if oy + h > BALL_CY + 47:
                oy = BALL_CY + 47 - h
            oy, ox = max(0, oy), min(max(0, ox), CELL_W - w)
            win_img = Image.new("RGBA", (CELL_W, CELL_H), (0, 0, 0, 0))
            win_img.alpha_composite(Image.fromarray(box), (ox, oy))
            win = np.array(win_img)
            if ys.min() <= 0 or ys.max() >= 175:
                notes.append(f"{take} f{n}: touches the take's top or bottom edge (flat cut)")
        cells.append(win)
    strip = Image.new("RGBA", (CELL_W * len(cells), CELL_H), (0, 0, 0, 0))
    for i, c in enumerate(cells):
        strip.alpha_composite(Image.fromarray(c), (i * CELL_W, 0))
    strip.save(OUT / "roll.png")
    (OUT / "roll.json").write_text(json.dumps({"cell": [CELL_W, CELL_H], "frames": len(cells), "ground_y": 195, "anchor_x": 111, "curl": [0, 1, 2], "tumble": list(range(3, 11)), "land": [11, 12, 13, 14], "ball_cy": BALL_CY}))
    print("roll.png", strip.size, len(cells), "frames")
    for n in notes:
        print("  note:", n)
    # the 3x sheet (and the silhouette test) for the lead
    proofs = ROOT / "proofs/r45/b/clips"
    proofs.mkdir(parents=True, exist_ok=True)
    for name, grey in (("roll_3x.png", False), ("roll_sil_3x.png", True)):
        cols, sc = 5, 2
        rows = (len(cells) + cols - 1) // cols
        sheet = Image.new("RGBA", (cols * CELL_W * sc, rows * CELL_H * sc), (26, 21, 38, 255))
        for k in range(len(cells)):
            c = strip.crop((k * CELL_W, 0, (k + 1) * CELL_W, CELL_H))
            if grey:
                al = c.getchannel("A")
                c = Image.new("RGBA", c.size, (230, 230, 240, 255))
                c.putalpha(al)
            sheet.alpha_composite(c.resize((CELL_W * sc, CELL_H * sc), Image.NEAREST), ((k % cols) * CELL_W * sc, (k // cols) * CELL_H * sc))
        sheet.save(proofs / name)


if __name__ == "__main__":
    main()
