"""Run 57 lane D: the new boss arena's painted depth bands (CLAUDE.md "Arenas": one picture per depth band, PixelLab create_image_pro with ONE style
image = a crop of our kept Wasteland bands; inpaint_image to extend sideways). This script only CUTS and GRADES the kept candidates (never draws):
  * far  = batch A1 seed 572 (the night sky, the broken wall with cranes and fires, the fortress and its crossing beams), scroll 0.08;
  * mid  = batch A2 seed 573 cut clear of its drawn frame (x 36..755, y 0..314), graded toward the night haze (atmospheric depth: the band recedes
    behind the fighters, a CALM COOL band; danger stays the brightest thing), scroll 0.3;
Writes art/arenas/wasteland57/<band>.png and data/bosses/r57_boss_rig_bands.json ({"on": false until the lead's look, "layers": [...] in
WastelandRoom's own layer format: id, path, scroll, x, y}) which lane W's arena reads; and a 1x mock beside the Eye's arena (proofs/r57/d/arena/).
python tools/r57d/arena57.py [--haze=0.38]"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
B = ROOT / "tools/r57d/src"  # the kept candidates (copied out of proofs/: a merge drops sparse proofs from disk)
OUT = ROOT / "art/arenas/wasteland57"
DATA = ROOT / "data/bosses/r57_boss_rig_bands.json"
HAZE = (34, 30, 52)  # the night air between the bands (the far band's own lower sky)
FLOOR_Y = 296  # W's arena floor (BOSS_DESIGN.md section 2)


def grade(a: np.ndarray, k: float, col: tuple[int, int, int] = HAZE) -> np.ndarray:
    out = a.copy()
    m = out[..., 3] > 0
    rgb = out[..., :3].astype(np.float32)
    out[..., :3] = np.where(m[..., None], rgb * (1 - k) + np.array(col, np.float32) * k, rgb).astype(np.uint8)
    return out


def calm_foot(a: np.ndarray, fighters: int = 64, feather: int = 40) -> np.ndarray:
    """the lead (00:50): the strip right above the walk line (his height) is the CALM COOL band: a step lighter and cooler (haze), no orange embers
    there; the detail stays above his head. The bottom `fighters` rows of the band get haze 0.62 and lose their warm pixels; `feather` rows above
    blend into it."""
    out = a.copy()
    H = out.shape[0]
    rgb = out[..., :3].astype(np.float32)
    m = out[..., 3] > 0
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    warm = (r > g + 18) & (r > b + 10)
    for y in range(H - fighters - feather, H):
        k = 0.62 if y >= H - fighters else 0.62 * (y - (H - fighters - feather)) / feather
        row = rgb[y]
        hz = np.array((58, 54, 82), np.float32)  # lighter + cooler than the rubble: the value of the Eye's trench wall behind him
        if y >= H - fighters - feather // 2:
            row = np.where(warm[y][:, None], np.full_like(row, 0) + row.mean(-1, keepdims=True), row)  # embers lose their colour
        rgb[y] = row * (1 - k) + hz * k
    out[..., :3] = np.where(m[..., None], rgb, out[..., :3]).astype(np.uint8)
    return out


def dim_beams(a: np.ndarray, top: int = 200, k: float = 0.72) -> np.ndarray:
    """the lead (00:50): the searchlight beams in the sky stay clearly dimmer than a danger mark: their pale pixels (bright, low saturation) above
    `top` are scaled down; the lit amber windows (saturated) keep their light."""
    out = a.copy()
    rgb = out[..., :3].astype(np.float32)
    mx, mn = rgb.max(-1), rgb.min(-1)
    sat = (mx - mn) / np.maximum(1.0, mx)
    beam = (mx > 120) & (sat < 0.35)
    beam[top:] = False
    rgb[beam] *= k
    out[..., :3] = rgb.astype(np.uint8)
    return out


def main() -> None:
    opt = {a[2:].split("=")[0]: a.split("=", 1)[1] for a in sys.argv[1:] if a.startswith("--") and "=" in a}
    haze = float(opt.get("haze", "0.38"))
    OUT.mkdir(parents=True, exist_ok=True)
    far = np.array(Image.open(B / "A1_far" / "cand_572.png").convert("RGBA"))
    far[..., 3] = 255
    Image.fromarray(far).save(OUT / "far.png")
    mid = np.array(Image.open(B / "A2_mid" / "cand_573.png").convert("RGBA"))[:315, 36:756].copy()
    mid[..., 3] = np.where(mid[..., 3] > 0, 255, 0)
    mid = grade(mid, haze)
    # extended right by inpaint (batch A2x seed 212: drawn from the graded band's right 192 px), graded a step more to sit in the same air
    ext = np.array(Image.open(B / "A2x_mid" / "cand_212.png").convert("RGBA"))[:315, 192:].copy()
    ext[..., 3] = np.where(ext[..., 3] > 0, 255, 0)
    ext = grade(ext, 0.18)
    mid = np.concatenate([mid, ext], axis=1)
    mid = calm_foot(mid)
    far = dim_beams(far)
    Image.fromarray(far).save(OUT / "far.png")
    Image.fromarray(mid).save(OUT / "mid.png")
    # the mid band's foot (its rubble) sits at the trench floor: the play layer covers what is under it
    mid_y = FLOOR_Y + 14 - mid.shape[0]
    layers = [
        {"id": "far_0", "path": "res://art/arenas/wasteland57/far.png", "scroll": 0.08, "x": 0, "y": -12},
        {"id": "mid_0", "path": "res://art/arenas/wasteland57/mid.png", "scroll": 0.3, "x": 0, "y": mid_y},
    ]
    play = assemble_floor()
    data = {"_about": "Run 57 lane D: the new boss arena's painted art (tools/r57d/arena57.py), read by R57ArenaArt.dress (game/bosses/wasteland/r57/"
                      "art/r57_arena_art.gd) which lane W's arena calls: the depth bands (WastelandRoom's layer format), the play pictures (the "
                      "trench floor, its top row ON W's walk line y 296), the watch tower (its plank tops ON W's planks 208 / 128), the seals' panels "
                      "(children of W's seal bodies). OFF until the lead's look in game.",
            "on": True, "layers": layers, "play": play,  # the lead 01:35: ON for the boss row (the row ON must never show grey plates)
            "tower": {"path": "res://art/arenas/wasteland57/tower.png", "x": 1068, "y": 96},
            # the near FOREGROUND at the two mouths only (never in front of the fight: x 1..86 and its mirror at the road's end), batch X4 seed 502
            "front": [{"path": "res://art/arenas/wasteland57/front_mouth.png", "x": 1, "y": 229},
                      {"path": "res://art/arenas/wasteland57/front_mouth.png", "x": 1920 - 1 - 85, "y": 229, "flip": True}],
            "seals": {"west": "res://art/arenas/wasteland57/seal.png", "west_at": [200, -48],
                      "east": "res://art/arenas/wasteland57/seal.png", "east_at": [1512, -48]}}
    DATA.write_text(json.dumps(data, indent=1), encoding="utf-8", newline="\n")
    mock(far, mid, mid_y)
    print("bands", OUT, DATA, "mid_y", mid_y)


def assemble_floor() -> list[dict]:
    """the floor pieces (proofs/r57/d/work/floor_piece0..4.png: inpaint chain, the walk line at canvas y 150) joined into 640-wide play pictures,
    their top row on W's walk line (world y 296)."""
    W = ROOT / "tools/r57d/src/work"
    parts = []
    for k in range(5):
        p = W / f"floor_piece{k}.png"
        if not p.exists():
            break
        a = np.array(Image.open(p).convert("RGBA"))[150:224]
        parts.append(a[:, 96:] if k == 0 else a[:, 128:])
    if not parts:
        return []
    strip = np.concatenate(parts, axis=1)
    strip[..., 3] = np.where(strip[..., 3] > 0, 255, 0)
    # the chain drifts darker piece by piece: a slow per-column gain (a 301-px running mean of the column's value, brought to the strip's mean)
    # evens the drift and keeps every local value step (the lit top row, stones, roots)
    rgb = strip[..., :3].astype(np.float32)
    lum = rgb.mean(-1)
    col = lum[4:].mean(0)
    k = 301
    pad = np.pad(col, (k // 2, k // 2), mode="edge")
    slow = np.convolve(pad, np.ones(k) / k, mode="valid")
    gain = np.clip(col.mean() / np.maximum(1.0, slow), 0.8, 1.25)
    strip[..., :3] = np.clip(rgb * gain[None, :, None], 0, 255).astype(np.uint8)
    out = []
    for i in range(3):
        piece = strip[:, i * 640:(i + 1) * 640]
        if piece.shape[1] == 0:
            break
        Image.fromarray(piece).save(OUT / f"play_{i:02d}.png")
        out.append({"path": f"res://art/arenas/wasteland57/play_{i:02d}.png", "x": i * 640, "y": FLOOR_Y})
    print("floor strip", strip.shape[1], "px wide ->", len(out), "play pictures")
    return out


def mock(far: np.ndarray, mid: np.ndarray, mid_y: int) -> None:
    sys.path.insert(0, str(HERE))
    import compose57 as C  # noqa: E402
    hero = Image.open(ROOT / "assets/approved/hero_pl/idle.png").convert("RGBA").crop((0, 0, 64, 64))
    shots = []
    for cam in (232, 600, 872):  # three camera x in the trench (W: 232..1512)
        v = Image.new("RGBA", (640, 360), (20, 18, 30, 255))
        fx = int(cam * 0.08)
        v.alpha_composite(Image.fromarray(far).crop((fx, 0, fx + 640, 336)), (0, -12))
        mx = int(cam * 0.3)
        v.alpha_composite(Image.fromarray(mid).crop((mx, 0, mx + 640, mid.shape[0])), (0, mid_y))
        floor = Image.new("RGBA", (640, 360 - FLOOR_Y), (30, 26, 34, 255))  # a stand-in for W's play layer
        v.alpha_composite(floor, (0, FLOOR_Y))
        boss = C.draw("stand", 0, aim_deg=0).transpose(Image.FLIP_LEFT_RIGHT)
        v.alpha_composite(boss, (420 - 120, FLOOR_Y - 172))
        v.alpha_composite(hero, (200 - 32, FLOOR_Y - 60))
        shots.append(v)
    g = Image.new("RGBA", (640 * 2 + 8, 360 * 2 + 8), (255, 0, 255, 255))
    for i, s in enumerate(shots):
        g.alpha_composite(s, ((i % 2) * 648, (i // 2) * 368))
    eye = Path("C:/Users/gaige/calamity-demo-3-ci3/proofs/r57/walk_r57eyex1_0502154e/stills/000600_wasteland_eye42_eye.jpg")
    if eye.exists():
        g.alpha_composite(Image.open(eye).convert("RGBA"), (648, 368))
    (ROOT / "proofs/r57/d/arena").mkdir(parents=True, exist_ok=True)
    g.save(ROOT / "proofs/r57/d/arena/mock_vs_eye_1x.png")


if __name__ == "__main__":
    main()
