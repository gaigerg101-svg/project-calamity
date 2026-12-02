"""Run 43 lane A, T1 (the Forest -> Snow hand-over, REDONE with generated art; GG 21 Nov: "redo it"). Built for the climb out (rooms/forest/join_hall: j0 0-640, j1 640-1920, floor y 320) when F2 WORLD > CLIMB-OUT SNOW is ON.
Run 42's try was a grade plus snow caps and read equal to the warm dusk village. This one is DRAWN, from PixelLab pictures kept in art/wip/r43a/t1/ (create_image_pro, style = our own Trail firs / the climb's roots, the Snow ramp + the hollow darks):
  1. a mid-depth fir layer (art/arenas/forest/t43_mid.png, scroll 0.7, behind the play band): from the bare trees the trunks THIN and then become firs: slender trunks with a small snowy crown first, then snow-laden spruces and groups of three,
     denser toward the pass; the sunset sky and the far valley stay (the lead's reading: keep what was beautiful);
  2. the road (art/arenas/forest/join43_road.png = join29_road_r30.png + drawn snow): drifts on the road that grow from nothing at world x 900 to a full cover at 1900 (irregular tops, a lit lip), snow heaped at each lamp post's foot,
     and snow-laden mossy roots on the verge (arching roots with snow in their hollows).
  python tools/r43a/t1_art.py"""
from __future__ import annotations

import json
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
ART = ROOT / "art" / "arenas" / "forest"
T1 = ROOT / "art" / "wip" / "r43a" / "t1"
SNOW = [tuple(int(h[i:i + 2], 16) for i in (1, 3, 5)) for h in ("#8f8aa0", "#767f9e", "#5e6a90", "#4a577f", "#394572")]
H = 720


def sprite(name: str) -> np.ndarray:
    return np.array(Image.open(T1 / (name + ".png")).convert("RGBA"))


def blit(dst: np.ndarray, spr: np.ndarray, x: int, y: int, only_empty: bool = False) -> None:
    h, w = spr.shape[:2]
    for i in range(h):
        Y = y + i
        if not 0 <= Y < dst.shape[0]:
            continue
        for j in range(w):
            X = x + j
            if 0 <= X < dst.shape[1] and spr[i, j, 3] > 0 and (not only_empty or dst[Y, X, 3] == 0):
                dst[Y, X] = spr[i, j]


def hash1(i: int, s: int) -> float:
    return ((i * 73856093) ^ (s * 19349663) ^ 0x5bd1e995) % 10007 / 10007.0


def mid_layer() -> np.ndarray:
    """1700 x 720: the trunks thin out and become firs. picture x = screen x + camera_left * 0.7 (scroll 0.7); the feet sit at picture y 686 (world y 326, under the play band's top y 320)."""
    W = 1700
    out = np.zeros((H, W, 4), np.uint8)
    cfg = json.loads((T1 / "bank.json").read_text(encoding="utf-8"))
    foot = 690
    for kind, name, px in cfg["mid"]:
        s = sprite(name)
        h, w = s.shape[:2]
        blit(out, s, px - w // 2, foot - h)
    return calm(out)


PAL = np.array([[int(h[i:i + 2], 16) for i in (1, 3, 5)] for h in ("#0d1024", "#131833", "#1a2142", "#222b54", "#2c3764", "#394572", "#4a577f", "#5e6a90", "#767f9e", "#12242f", "#193340", "#21434d")], dtype=np.int32)


def calm(a: np.ndarray, k: float = 0.86) -> np.ndarray:
    """the fir layer is one step calmer than the pictures (the hero and the lamp pools stay the brightest things): every colour x k, snapped back to the pictures' own 12-colour palette."""
    m = a[..., 3] > 0
    rgb = (a[..., :3][m].astype(np.float32) * k)
    d = ((rgb[:, None, :] - PAL[None].astype(np.float32)) ** 2).sum(axis=2)
    a[..., :3][m] = PAL[d.argmin(axis=1)].astype(np.uint8)
    return a


def road() -> np.ndarray:
    base = np.array(Image.open(ART / "join29_road_r30.png").convert("RGBA"))
    out = base.copy()
    al = out[..., 3] > 0
    cols = [int(np.argmax(al[:, x])) if al[:, x].any() else 700 for x in range(out.shape[1])]
    # 1. drifts on the road: coverage grows from world x 900 (chunk-local 260) to 1900 (1260)
    for x in range(out.shape[1]):
        wx = x + 640
        c = float(np.clip((wx - 900.0) / 900.0, 0.0, 1.0))
        c = c * c * (3.0 - 2.0 * c)
        n = 0.5 + 0.5 * np.sin(x / 23.0 + 1.3) * np.sin(x / 57.0 + 0.4) + 0.25 * np.sin(x / 9.0)
        if n > 1.0 - c * 1.15:
            th = int(1 + 6.0 * c * (0.4 + 0.6 * abs(np.sin(x / 31.0 + 2.0))) + 3.0 * c * hash1(x // 5, 11))
            y0 = cols[x]
            for k in range(th):
                Y = y0 - th + k + 2
                if 0 <= Y < out.shape[0]:
                    out[Y, x, :3] = SNOW[0] if k == 0 else (SNOW[1] if k == 1 else SNOW[2 if k < th - 2 else 3])
                    out[Y, x, 3] = 255
    # 2. snow heaped at each lamp post's foot (local x ~390 and ~910)
    for lx in (390, 910):
        for dx in range(-22, 23):
            hh = int(7 * max(0.0, 1.0 - (abs(dx) / 22.0) ** 1.6))
            X = lx + dx
            if 0 <= X < out.shape[1]:
                for k in range(hh):
                    Y = cols[X] - hh + k + 2
                    out[Y, X, :3] = SNOW[0] if k == 0 else (SNOW[1] if k < 3 else SNOW[2])
                    out[Y, X, 3] = 255
    # 3. snow-laden mossy roots on the verge (kept pictures), feet sunk 4 px, only the right two thirds
    cfg = json.loads((T1 / "bank.json").read_text(encoding="utf-8"))
    for name, lx in cfg["roots"]:
        s = sprite(name)
        h, w = s.shape[:2]
        x0 = lx - w // 2
        top = min(cols[max(0, min(out.shape[1] - 1, lx + k))] for k in range(-w // 3, w // 3, 6))
        blit(out, s, x0, top + 4 - h, only_empty=True)
    return out


def main() -> int:
    Image.fromarray(mid_layer()).save(ART / "t43_mid.png", optimize=True)
    Image.fromarray(road()).save(ART / "join43_road.png", optimize=True)
    print("wrote t43_mid.png and join43_road.png")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
