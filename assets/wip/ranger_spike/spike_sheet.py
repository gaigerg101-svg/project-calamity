#!/usr/bin/env python3
"""Run 08 A2 ranger spike: snap the PixelLab draw-and-release keys to the hero palette, find the hand sockets, layer the
code-drawn bow (bow_layer.py) at the front fist, and write the 3x contact sheet sheet.png. WIP only; nothing is wired in.

    python -I assets/wip/ranger_spike/spike_sheet.py

Inputs: keys/<aim|full|release>_east.png (create_character_state of "Morcant", east), takes/<name>/fNN.png (pixminimax).
Sockets: skin blobs after snap_hero (hero_skin ramp); front fist = the skin blob furthest forward (largest x) below the
head line; back hand = the other small skin blob that is not the face. Printed per drawing and written to sockets.json.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
sys.path.insert(0, str(ROOT / "tools" / "pixellab"))
sys.path.insert(0, str(HERE))
from pl_common import snap_hero  # noqa: E402
from bow_layer import CELL, GRIP, STATES, cell as bow_cell  # noqa: E402

SKIN = [(176, 141, 87), (156, 106, 66), (239, 184, 147), (192, 122, 98)]  # snap_hero puts PixelLab skin on these (as tools/pixellab/hand_probe.py)
K = 3
BG = (46, 33, 77, 255)


def font(n: int) -> ImageFont.ImageFont:
    for f in ("arialbd.ttf", "arial.ttf"):
        try:
            return ImageFont.truetype(f, n)
        except OSError:
            pass
    return ImageFont.load_default()


def load(p: Path) -> np.ndarray:
    return snap_hero(np.array(Image.open(p).convert("RGBA")))


def sockets(f: np.ndarray) -> dict:
    m = np.zeros(f.shape[:2], bool)
    for c in SKIN:
        m |= (f[..., :3] == np.array(c)).all(axis=2) & (f[..., 3] == 255)
    lab, n = ndimage.label(m, structure=np.ones((3, 3), bool))
    blobs = []
    for i in range(1, n + 1):
        ys, xs = np.nonzero(lab == i)
        blobs.append({"n": len(xs), "cx": float(xs.mean()), "cy": float(ys.mean()), "x1": int(xs.max()), "y0": int(ys.min())})
    if not blobs:
        return {"front": None, "back": None}
    h = f.shape[0]
    ys_op = np.nonzero(f[..., 3] == 255)[0]
    top, bot = int(ys_op.min()), int(ys_op.max())
    upper = [b for b in blobs if b["cy"] < top + 0.45 * (bot - top)]  # hands at shoulder height or above; the coat trim is lower
    front = max(upper, key=lambda b: b["x1"]) if upper else None
    head = [b for b in upper if b is not front]
    # the face: the biggest remaining blob near the top; the back hand: any other upper blob (the hand at the cheek touches the face)
    face = max(head, key=lambda b: b["n"]) if head else None
    others = [b for b in head if b is not face and b["n"] >= 3]
    back = max(others, key=lambda b: b["n"]) if others else None
    r = lambda b: [int(round(b["cx"])), int(round(b["cy"]))] if b else None  # noqa: E731
    return {"front": r(front), "back": r(back), "face": r(face)}


def with_bow(f: np.ndarray, sock: dict, state: str, angle_k: int = 0) -> tuple[np.ndarray, float | None]:
    """Body + bow cell at the front fist, the fist repainted on top of the grip. Returns the image (on a 96x96 canvas,
    body at (16, 16)) and the distance in px from the bow's nock point to the back hand (None at rest)."""
    sheet = np.array(Image.open(HERE / f"bow_{state}.png").convert("RGBA"))
    bc = bow_cell(sheet, angle_k)
    canvas = Image.new("RGBA", (96, 96), (0, 0, 0, 0))
    ox, oy = 16, 16
    body = Image.fromarray(f, "RGBA")
    canvas.alpha_composite(body, (ox, oy))
    if not sock["front"]:
        return np.array(canvas), None
    fx, fy = sock["front"]
    bow = Image.fromarray(bc, "RGBA")
    bx, by = ox + fx - GRIP[0], oy + fy - GRIP[1]
    layer = Image.new("RGBA", (96, 96), (0, 0, 0, 0))
    layer.paste(bow, (bx, by), bow)
    canvas.alpha_composite(layer)
    # the fist over the grip: repaint skin pixels within 3 px of the socket
    a = np.array(canvas)
    for dy in range(-3, 4):
        for dx in range(-3, 4):
            x, y = fx + dx, fy + dy
            if 0 <= x < f.shape[1] and 0 <= y < f.shape[0] and tuple(f[y, x, :3]) in SKIN and f[y, x, 3] == 255:
                a[oy + y, ox + x] = f[y, x]
    gap = None
    _, draw = STATES[state]
    if draw and sock["back"]:
        nx, ny = fx - draw, fy
        gap = float(np.hypot(sock["back"][0] - nx, sock["back"][1] - ny))
    return a, gap


def up(a: np.ndarray, k: int = K) -> Image.Image:
    im = Image.fromarray(a, "RGBA")
    return im.resize((im.width * k, im.height * k), Image.NEAREST)


def main() -> int:
    keys = {n: load(HERE / "keys" / f"{n}_east.png") for n in ("aim", "full", "release")}
    for n, f in keys.items():
        Image.fromarray(f, "RGBA").save(HERE / "keys" / f"{n}_east_snapped.png")
    key_state = {"aim": "rest", "full": "full", "release": "rest"}
    takes = {}
    for t in sorted((HERE / "takes").glob("*")) if (HERE / "takes").exists() else []:
        fr = [snap_hero(np.array(Image.open(p).convert("RGBA"))) for p in sorted(t.glob("f*.png"))]
        if fr:
            takes[t.name] = fr
    socks: dict = {}
    rows: list[tuple[str, list[tuple[str, Image.Image]]]] = []

    # row 1: the bow, three draw states at angle 0, then the full state at 8 of the 32 angles
    r1 = []
    for st in STATES:
        sh = np.array(Image.open(HERE / f"bow_{st}.png").convert("RGBA"))
        c = bow_cell(sh, 0)[24:72, 24:72]
        r1.append((f"bow {st}", up(c)))
    sh = np.array(Image.open(HERE / "bow_full.png").convert("RGBA"))
    for k in (28, 30, 2, 4, 8, 12, 16, 24):
        r1.append((f"full @{k * 11.25:.0f}°", up(bow_cell(sh, k)[24:72, 24:72])))
    rows.append(("Bow layer (code-drawn, RotSprite 32 angles; 48x48 crops)", r1))

    # row 2: the three PixelLab keys, raw (snapped) and with the bow at the front-fist socket
    r2 = []
    for n, f in keys.items():
        s = sockets(f)
        socks[f"key_{n}"] = s
        r2.append((f"key {n}", up(np.pad(f, ((16, 16), (16, 16), (0, 0))))))
    for n, f in keys.items():
        a, gap = with_bow(f, socks[f"key_{n}"], key_state[n])
        socks[f"key_{n}"]["bow"] = key_state[n]
        socks[f"key_{n}"]["nock_to_back_hand_px"] = None if gap is None else round(gap, 1)
        lab = f"{n} + bow {key_state[n]}" + (f" (nock gap {gap:.0f}px)" if gap is not None else "")
        r2.append((lab, up(a)))
    rows.append(("Body keys: PixelLab create_character_state of Morcant, east, snapped to the hero palette; bow layered at the hand socket", r2))

    # rows 3+: the in-between takes with the bow
    for name, frames in takes.items():
        r = []
        for i, f in enumerate(frames):
            s = sockets(f)
            socks[f"{name}_f{i:02d}"] = s
            if "draw" in name:
                st = "rest" if i < 3 else ("half" if i < 6 else "full")
            else:
                st = "full" if i == 0 else "rest"
            a, gap = with_bow(f, s, st)
            s["bow"], s["nock_to_back_hand_px"] = st, None if gap is None else round(gap, 1)
            r.append((f"f{i} {st}" + (f" gap {gap:.0f}" if gap is not None else ""), up(a)))
        rows.append((f"Take {name} (pixminimax, 3x), bow state by frame", r))

    # sheet layout: each row = title + its cells left to right (wrapping)
    W = 1900
    ims, y = [], 0
    for title, cells in rows:
        x, line_h, placed = 10, 0, []
        cy = y + 34
        for lab, im in cells:
            if x + im.width > W - 10:
                x, cy = 10, cy + line_h + 22
                line_h = 0
            placed.append((lab, im, x, cy))
            x += im.width + 8
            line_h = max(line_h, im.height)
        ims.append((title, placed, y))
        y = cy + line_h + 30
    sheet = Image.new("RGBA", (W, y), (18, 16, 26, 255))
    d = ImageDraw.Draw(sheet)
    for title, placed, ty in ims:
        d.text((10, ty + 6), title, fill=(255, 230, 140, 255), font=font(20))
        for lab, im, x, cy in placed:
            bg = Image.new("RGBA", im.size, BG)
            bg.alpha_composite(im)
            sheet.paste(bg, (x, cy))
            d.text((x + 2, cy + im.height + 2), lab, fill=(220, 220, 235, 255), font=font(13))
    sheet.save(HERE / "sheet.png")
    (HERE / "sockets.json").write_text(json.dumps(socks, indent=1), encoding="utf-8")
    for k, v in socks.items():
        print(k, v)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
