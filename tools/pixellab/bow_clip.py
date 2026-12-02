#!/usr/bin/env python3
"""Run 09 A1: the ranger's standing draw and release, in the game (the Run 08 spike method).

    python -I tools/pixellab/bow_clip.py

Writes
  assets/approved/hero_pl/bow/bow_<state>.png   the ONE bow (assets/wip/ranger_spike/bow_layer.py master), pre-rotated OFFLINE
                                                with RotSprite at 32 angles, one sheet per draw state: rest (straight string) and
                                                d08..d22 (the nock 8..22 px behind the grip). Grip at (48, 48) of a 96x96 cell.
  assets/approved/hero_pl/bow/arrow.png         the nocked arrow, 32 angles, its nock at (48, 48), pointing along the angle
  data/anim/hero_pl/bow_layer.json              cell, grip, angles, states (nock per state)
  assets/approved/hero_pl/bow_draw.png  + data/anim/hero_pl/bow_draw.json    sagitta_draw's body (sprite_anim bow_draw)
  assets/approved/hero_pl/bow_loose.png + data/anim/hero_pl/bow_loose.json   sagitta_quick's body (sprite_anim bow_loose)
  assets/wip/ranger_r9/sheet_a1.png             the 3x contact sheet (every drawing with the bow and arrow layers on)

Per drawing (`bow` in the clip JSON): the bow hand (front fist) and the back hand found on the snapped drawing, the draw state and
angle chosen so the string's nock lands on the back hand ("set the nock per drawing from the back-hand socket"), and whether the
nocked arrow shows. Same state + angle = the same cell = the same pixels on every drawing (the same-bow test).
"""
from __future__ import annotations

import json
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "pixellab"))
sys.path.insert(0, str(ROOT / "assets" / "wip" / "ranger_spike"))
from pl_common import snap_hero, rear_foot_x  # noqa: E402
from sword_layer import rotsprite  # noqa: E402
import bow_layer as BL  # noqa: E402

WIP = ROOT / "assets" / "wip" / "ranger_r9"
SPIKE = ROOT / "assets" / "wip" / "ranger_spike"
OUT_ART = ROOT / "assets" / "approved" / "hero_pl"
OUT_DATA = ROOT / "data" / "anim" / "hero_pl"
CELL_W, CELL_H = 96, 80
ANCHOR = (44, 75)          # the feet point (hero origin) in the cell
REAR_FOOT_DX = -4.5        # idle: rear boot x - anchor x (idle.json feet_x 27.5, anchor 32)
DRAWS = list(range(8, 27))
LONG_DRAWS = list(range(27, 33))  # Run 10 A: the straight-down air shot holds the back hand at the chest, 31 px from the fist under him (CLIP_OPTS "long")
R10 = ROOT / "assets" / "wip" / "ranger_r10" / "keys"
R21 = ROOT / "assets" / "wip" / "ranger_r21" / "keys"  # Run 21 A (P2): the release keys of the up / air bands
HALF_DRAWS = [10]  # the half drawing's string: 10 px behind the grip (full draws are 14-22)  # A3: up to 26 for the up-forward drawing (its back hand sits further from the fist)  # nock distances behind the grip, px
NEAR_DEG = 22.5            # a drawing's own bow angle may tilt this far from forward to meet the back hand
SKIN = [(176, 141, 87), (156, 106, 66), (239, 184, 147), (192, 122, 98)]
LEATHER = [(59, 34, 31), (107, 66, 48), (156, 106, 66)]
GOLD = [(176, 141, 87)]
INK, SHAFT, HEAD, HEAD_L, FLETCH = (11, 9, 18), (107, 66, 48), (181, 180, 208), (244, 238, 224), (46, 208, 190)
ARROW_LEN = 24  # nock to tip

# clip -> drawings: (name, source, hold, kind) kind: aim (rest, no arrow), draw (nock on the back hand, arrow nocked), loose (rest, no arrow)
CLIPS = {
    "bow_draw": [
        ("aim", WIP / "keys" / "aimA_east.png", 2, "aim"),
        ("half", SPIKE / "takes" / "r8_bow_draw" / "f05.png", 2, "half"),
        ("full", SPIKE / "keys" / "full_east.png", 30, "draw"),  # A3: covers the right-click charge (sagitta_charge waits on frame 25)
    ],
    "bow_loose": [
        ("full", SPIKE / "keys" / "full_east.png", 1, "draw"),
        ("release", SPIKE / "takes" / "r8_bow_release" / "f03.png", 5, "loose"),  # the release key has 33 leather px (satchel drift): take f03 has 72
        ("follow", SPIKE / "takes" / "r8_bow_release" / "f04.png", 6, "loose"),
        ("recover", WIP / "keys" / "aimA_east.png", 9, "aim"),
    ],
    # (recover holds 9: the quick shot is 21 frames since its recovery went 18 -> 19 to keep the 20-frame hold-repeat cadence)
    # Run 09 A2: the running and air versions (HeroPLVisual._pick_version: <clip>_run when he runs into the shot, <clip>_air in the air).
    # Keys = create_character_state of the R8 full-draw state (docs/pixellab_log_r9a.md); same holds as the standing clips.
    "bow_draw_run": [
        ("aim", WIP / "keys" / "run_aim_east.png", 2, "aim"),
        ("half", WIP / "keys" / "run_full_east.png", 2, "half"),
        ("full", WIP / "keys" / "run_full_east.png", 30, "draw"),
    ],
    "bow_loose_run": [
        ("full", WIP / "keys" / "run_full_east.png", 1, "draw"),
        ("release", WIP / "keys" / "run_release_east.png", 5, "loose"),
        ("follow", WIP / "keys" / "run_release_east.png", 6, "loose"),
        ("recover", WIP / "keys" / "run_aim_east.png", 9, "aim"),
    ],
    "bow_draw_air": [
        ("aim", WIP / "keys" / "air_full_east.png", 2, "draw"),  # the air aim key is 51 px tall (> 48 + 2) and already at the cheek: the full-draw key from the first tick
        ("half", WIP / "keys" / "air_full_east.png", 2, "half"),
        ("full", WIP / "keys" / "air_full_east.png", 30, "draw"),
    ],
    "bow_loose_air": [
        ("full", WIP / "keys" / "air_full_east.png", 1, "draw"),
        ("release", WIP / "keys" / "air_release_east.png", 5, "loose"),
        ("follow", WIP / "keys" / "air_release_east.png", 6, "loose"),
        ("recover", WIP / "keys" / "air_full_east.png", 9, "loose"),  # Run 21 A: was the release drawing again (one picture for 20 ticks)
    ],
    # Run 09 A3: up-forward and down-forward aims (HeroPLVisual._dir_variant: <clip>_upfwd / <clip>_downfwd while the shot is aimed there).
    # The release keys came back wrong (upfwd: the hand still at the cheek; downfwd: both arms out level, rejected): the loose clips hold the
    # full-draw drawing with the bow at rest after the release.
    "bow_draw_upfwd": [
        ("aim", WIP / "keys" / "upfwd_full_east.png", 2, "draw"),
        ("half", WIP / "keys" / "upfwd_full_east.png", 2, "half"),
        ("full", WIP / "keys" / "upfwd_full_east.png", 30, "draw"),
    ],
    "bow_loose_upfwd": [
        ("full", WIP / "keys" / "upfwd_full_east.png", 1, "draw"),
        ("release", WIP / "keys" / "upfwd_release_east.png", 5, "loose"),
        ("follow", WIP / "keys" / "upfwd_release_east.png", 6, "loose"),
        ("recover", WIP / "keys" / "upfwd_full_east.png", 9, "loose"),
    ],
    "bow_draw_downfwd": [
        ("aim", WIP / "keys" / "downfwd_full_east.png", 2, "draw"),
        ("half", WIP / "keys" / "downfwd_full_east.png", 2, "half"),
        ("full", WIP / "keys" / "downfwd_full_east.png", 30, "draw"),
    ],
    "bow_loose_downfwd": [
        ("full", WIP / "keys" / "downfwd_full_east.png", 1, "draw"),
        ("release", WIP / "keys" / "downfwd_releaseB_east.png", 5, "loose"),
        ("follow", WIP / "keys" / "downfwd_releaseB_east.png", 6, "loose"),
        ("recover", WIP / "keys" / "downfwd_full_east.png", 9, "loose"),
    ],
    # Run 09 aim bands (GG after build b2: "unique sprites" for up / angled / down aims). One full-body drawing set per band.
    # Run 10 A (brief item 3): the standing UP band is a braced crouch (52 px, was 55 with the arm overhead); the release keeps the crouch with the bow at rest
    "bow_draw_up": [
        ("aim", R10 / "up_crouch_full_east.png", 2, "draw"),
        ("half", R10 / "up_crouch_full_east.png", 2, "half"),
        ("full", R10 / "up_crouch_full_east.png", 30, "draw"),
    ],
    # Run 21 A (P2, the bow audit: this clip showed ONE picture for 21 ticks): the release drawing (R21 / up_crouch_release, PixelLab state of the
    # crouch key itself, docs/pixellab_log_r21.md), the back hand flung down after the shot
    "bow_loose_up": [
        ("full", R10 / "up_crouch_full_east.png", 1, "draw"),
        ("release", R21 / "up_crouch_release_east.png", 5, "loose"),
        ("follow", R21 / "up_crouch_release_east.png", 6, "loose"),
        ("recover", R10 / "up_crouch_full_east.png", 9, "loose"),
    ],
    # Run 21 A (P2): the air releases of the up, up-forward and down-forward bands (the air shot showed the STANDING loose drawing in the air)
    "bow_loose_up_air": [
        ("full", WIP / "keys" / "up_air_full_east.png", 1, "draw"),
        ("release", R21 / "up_air_release_east.png", 5, "loose"),
        ("follow", R21 / "up_air_release_east.png", 6, "loose"),
        ("recover", WIP / "keys" / "up_air_full_east.png", 9, "loose"),
    ],
    "bow_loose_upfwd_air": [
        ("full", WIP / "keys" / "upfwd_air_full_east.png", 1, "draw"),
        ("release", R21 / "upfwd_air_release_east.png", 5, "loose"),
        ("follow", R21 / "upfwd_air_release_east.png", 6, "loose"),
        ("recover", WIP / "keys" / "upfwd_air_full_east.png", 9, "loose"),
    ],
    "bow_loose_downfwd_air": [
        ("full", WIP / "keys" / "downfwd_air_full_east.png", 1, "draw"),
        ("release", R21 / "downfwd_air_release_east.png", 5, "loose"),
        ("follow", R21 / "downfwd_air_release_east.png", 6, "loose"),
        ("recover", WIP / "keys" / "downfwd_air_full_east.png", 9, "loose"),
    ],
    "bow_draw_up_air": [
        ("aim", WIP / "keys" / "up_air_full_east.png", 2, "draw"),
        ("half", WIP / "keys" / "up_air_full_east.png", 2, "half"),
        ("full", WIP / "keys" / "up_air_full_east.png", 30, "draw"),
    ],
    "bow_draw_upfwd_air": [
        ("aim", WIP / "keys" / "upfwd_air_full_east.png", 2, "draw"),
        ("half", WIP / "keys" / "upfwd_air_full_east.png", 2, "half"),
        ("full", WIP / "keys" / "upfwd_air_full_east.png", 30, "draw"),
    ],
    "bow_draw_downfwd_air": [
        ("aim", WIP / "keys" / "downfwd_air_full_east.png", 2, "draw"),
        ("half", WIP / "keys" / "downfwd_air_full_east.png", 2, "half"),
        ("full", WIP / "keys" / "downfwd_air_full_east.png", 30, "draw"),
    ],
    # Run 10 A (brief item 3): the DOWN band's new key: the bow arm straight down under him, the back hand at the chest (the bow points down, was 22.5 degrees)
    "bow_draw_down": [
        ("aim", R10 / "down_air_full_east.png", 2, "draw"),
        ("half", R10 / "down_air_full_east.png", 2, "draw"),  # the half string cannot reach the chest hand from under him: full from the first tick
        ("full", R10 / "down_air_full_east.png", 30, "draw"),
    ],
    "bow_loose_down": [  # Run 21 A (P2): + the release drawing (one picture for 21 ticks before)
        ("full", R10 / "down_air_full_east.png", 1, "draw"),
        ("release", R21 / "down_air_release_east.png", 2, "loose"),
        ("follow", R21 / "down_air_release_east.png", 9, "loose"),
        ("recover", R10 / "down_air_full_east.png", 9, "loose"),
    ],
    # Run 10 A (brief item 3): the full-charge hold for lane C's bow laser: a braced wide stance at full draw (ground) and its air twin. One drawing,
    # held while the charge is full (lane C names `bow_charge_full` as the hold move's body clip; HeroPLVisual picks `_air` in the air).
    "bow_charge_full": [
        ("full", R10 / "charge_full_east.png", 30, "draw"),
    ],
    "bow_charge_full_air": [  # the new air key (R10 / charge_full_air_east.png) hides the satchel behind the tucked legs (53 leather px < 60): the air full draw
        ("full", WIP / "keys" / "air_full_east.png", 30, "draw"),
    ],
}
# per clip: the bow's base angle step (the drawing's arrow line) and how far down the body the hands are looked for (share of the height)
CLIP_OPTS = {"bow_loose_air": {"align_body": True}, "bow_draw_upfwd": {"base_k": -4}, "bow_loose_upfwd": {"base_k": -4}, "bow_draw_upfwd_air": {"base_k": -4, "front": "top"},
             "bow_draw_downfwd": {"base_k": 4, "band": 0.72}, "bow_loose_downfwd": {"base_k": 4, "band": 0.72}, "bow_draw_downfwd_air": {"base_k": 4, "band": 0.72},
             "bow_draw_up": {"base_k": -8, "front": "top", "steepest": True, "lock": True}, "bow_loose_up": {"base_k": -8, "front": "top", "steepest": True, "lock": True, "loose_k": -5},
             "bow_draw_up_air": {"base_k": -8, "front": "top", "steepest": True, "lock": True},
             "bow_loose_up_air": {"base_k": -8, "front": "top", "steepest": True, "lock": True, "loose_k": -8, "align_hand": True},
             "bow_loose_upfwd_air": {"base_k": -4, "front": "top", "align_hand": True}, "bow_loose_downfwd_air": {"base_k": 4, "band": 0.72, "align_hand": True},
             "bow_draw_down": {"base_k": 8, "front": "bottom", "lim": 8, "steepest": True, "lock": True, "long": True}, "bow_loose_down": {"base_k": 8, "front": "bottom", "lim": 8, "steepest": True, "lock": True, "long": True, "align_hand": True}}


def best_shift(a: np.ndarray, b: np.ndarray, r: int = 12) -> tuple[int, int]:
    """Run 21 A: the (dx, dy) that moves silhouette b onto silhouette a best (most shared opaque pixels; ties: the smallest move)."""
    best, bs = -1, (0, 0)
    for dy in range(-r, r + 1):
        bb = np.roll(b, dy, axis=0)
        for dx in range(-r, r + 1):
            n = int(np.logical_and(a, np.roll(bb, dx, axis=1)).sum())
            if n > best or (n == best and abs(dx) + abs(dy) < abs(bs[0]) + abs(bs[1])):
                best, bs = n, (dx, dy)
    return bs


def state_name(draw: int) -> str:
    return "rest" if draw == 0 else f"d{draw:02d}"


def bow_master(draw: int) -> np.ndarray:
    """bow_layer.master with any draw length: the limbs bend back further the further the string is drawn."""
    back = 3 if draw == 0 else 3 + round(4 * draw / 20)
    BL.STATES["_x"] = (back, draw)
    m, _ = BL.master("_x")
    del BL.STATES["_x"]
    return m


def arrow_master() -> np.ndarray:
    im = np.zeros((96, 96, 4), np.uint8)
    gx, gy = 48, 48
    for x in range(0, ARROW_LEN - 3):
        im[gy, gx + x] = (*SHAFT, 255)
    for x in (0, 1, 2):  # fletching: teal above and below the tail
        im[gy - 1, gx + x] = (*FLETCH, 255)
        im[gy + 1, gx + x] = (*FLETCH, 255)
    tip = gx + ARROW_LEN
    im[gy, tip - 3:tip] = (*HEAD, 255)
    im[gy, tip] = (*HEAD_L, 255)
    im[gy - 1, tip - 2] = (*INK, 255)
    im[gy + 1, tip - 2] = (*INK, 255)
    return im


def sheet_of(m: np.ndarray) -> np.ndarray:
    cells = [rotsprite(m, k * BL.STEP, BL.GRIP) for k in range(BL.ANGLES)]
    rows = [np.concatenate(cells[r * BL.COLUMNS:(r + 1) * BL.COLUMNS], axis=1) for r in range(BL.ANGLES // BL.COLUMNS)]
    return np.concatenate(rows, axis=0)


def cell(sh: np.ndarray, k: int) -> np.ndarray:
    r, c = divmod(k % BL.ANGLES, BL.COLUMNS)
    return sh[r * 96:(r + 1) * 96, c * 96:(c + 1) * 96]


def nock_at(draw: int, k: int) -> tuple[float, float]:
    """The nock point relative to the grip after the bow is turned k steps (clockwise on screen)."""
    a = math.radians(k * BL.STEP)
    return (-draw * math.cos(a), -draw * math.sin(a))


def hands(f: np.ndarray, band: float = 0.45, mode: str = "right") -> dict:
    m = np.zeros(f.shape[:2], bool)
    for c in SKIN:
        m |= (f[..., :3] == np.array(c)).all(axis=2) & (f[..., 3] == 255)
    lab, n = ndimage.label(m, structure=np.ones((3, 3), bool))
    ys_op = np.nonzero(f[..., 3] == 255)[0]
    top, bot = int(ys_op.min()), int(ys_op.max())
    blobs = []
    for i in range(1, n + 1):
        ys, xs = np.nonzero(lab == i)
        blobs.append({"n": len(xs), "cx": float(xs.mean()), "cy": float(ys.mean()), "x1": int(xs.max()), "y0": int(ys.min()), "px": list(zip(xs.tolist(), ys.tolist()))})
    upper = [b for b in blobs if b["cy"] < top + band * (bot - top)]
    if mode == "top":  # the bow fist raised above the head
        upper = [b for b in blobs if b["n"] >= 3]
        front = min(upper, key=lambda b: b["y0"])
    elif mode == "bottom":  # the bow fist pointing down below him
        upper = [b for b in blobs if b["n"] >= 3]
        front = max(upper, key=lambda b: b["cy"])
    else:
        front = max(upper, key=lambda b: b["x1"])
    rest = [b for b in upper if b is not front and b["n"] >= 3]
    face = max(rest, key=lambda b: b["n"]) if rest else None
    others = [b for b in rest if b is not face]
    back = max(others, key=lambda b: b["n"]) if others else None
    # the fist pixel: the front blob's row nearest its centre, its x at the blob's middle
    fx, fy = int(round(front["cx"])), int(round(front["cy"]))
    return {"front": (fx, fy), "back": back, "front_px": front["px"]}


def place(src: Path) -> np.ndarray:
    f = snap_hero(np.array(Image.open(src).convert("RGBA")))
    ys, xs = np.nonzero(f[..., 3] == 255)
    bottom = int(ys.max())
    rx = rear_foot_x(f)
    dx = int(round(ANCHOR[0] + REAR_FOOT_DX - rx))
    dy = ANCHOR[1] - bottom
    out = np.zeros((CELL_H, CELL_W, 4), np.uint8)
    for y, x in zip(ys, xs):
        X, Y = x + dx, y + dy
        if 0 <= X < CELL_W and 0 <= Y < CELL_H:
            out[Y, X] = f[y, x]
    return out


def pick_bow(h: dict, kind: str, base_k: int = 0, lim_over: int | None = None, steepest: bool = False, long: bool = False, loose_k: int | None = None) -> dict:
    fx, fy = h["front"]
    if kind not in ("draw", "half") or h["back"] is None:
        k0 = loose_k if (loose_k is not None and kind == "loose") else base_k  # Run 10 A: the release keeps the full draw's angle (critic: a 45 degree snap)
        return {"state": "rest", "draw": 0, "angle_k": k0 % BL.ANGLES, "arrow": False, "gap": None}
    pts = np.array(h["back"]["px"], float)
    best = None
    lim = lim_over if lim_over is not None else int(NEAR_DEG / BL.STEP) + (2 if base_k else 0)
    ok_steep = None  # (|k - base| , d, k, gap): the angle closest to the band's own (straight up) whose nock still meets the hand (<= 1 px)
    for k in range(base_k - lim, base_k + lim + 1):
        for d in (HALF_DRAWS if kind == "half" else (DRAWS + LONG_DRAWS if long else DRAWS)):  # lead: the half drawing pulls a genuinely shorter string (aim -> half -> full)
            nx, ny = nock_at(d, k)
            gap = float(np.min(np.hypot(pts[:, 0] - (fx + nx), pts[:, 1] - (fy + ny))))
            score = gap + 0.02 * abs(k - base_k)
            if best is None or score < best[0]:
                best = (score, d, k, gap)
            if steepest and kind == "draw" and gap <= 1.0 and (ok_steep is None or abs(k - base_k) < ok_steep[0] or (abs(k - base_k) == ok_steep[0] and gap < ok_steep[3])):
                ok_steep = (abs(k - base_k), d, k, gap)
    _, d, k, gap = best
    if ok_steep is not None:
        _, d, k, gap = ok_steep
    return {"state": state_name(d), "draw": d, "angle_k": k % BL.ANGLES, "arrow": True, "gap": round(gap, 2)}


def composite(body: np.ndarray, key: dict, sheets: dict, arrow_sh: np.ndarray) -> np.ndarray:
    canvas = np.zeros((CELL_H + 32, CELL_W + 32, 4), np.uint8)
    ox = oy = 16
    canvas[oy:oy + CELL_H, ox:ox + CELL_W] = body
    fx, fy = key["x"], key["y"]

    def paste(c: np.ndarray) -> None:
        bx, by = ox + fx - 48, oy + fy - 48
        for y, x in zip(*np.nonzero(c[..., 3] == 255)):
            X, Y = bx + x, by + y
            if 0 <= X < canvas.shape[1] and 0 <= Y < canvas.shape[0]:
                canvas[Y, X] = c[y, x]
    paste(cell(sheets[key["state"]], key["angle_k"]))
    if key["arrow"]:
        nx, ny = nock_at(key["draw"], key["angle_k"])
        ac = cell(arrow_sh, key["angle_k"])
        bx, by = ox + fx + int(round(nx)) - 48, oy + fy + int(round(ny)) - 48
        for y, x in zip(*np.nonzero(ac[..., 3] == 255)):
            canvas[by + y, bx + x] = ac[y, x]
    for (x, y) in key["fist_px"]:  # the fist over the grip
        canvas[oy + y, ox + x] = body[y, x]
    return canvas


def count(f: np.ndarray, cols: list) -> int:
    m = np.zeros(f.shape[:2], bool)
    for c in cols:
        m |= (f[..., :3] == np.array(c)).all(axis=2) & (f[..., 3] == 255)
    return int(m.sum())


def main() -> int:
    only = [a.split("=", 1)[1].split(",") for a in sys.argv[1:] if a.startswith("--only=")]
    only_set = set(only[0]) if only else None  # Run 21 A: --only=clip,clip rebuilds just those clips (bow sheets and other clips untouched)
    (OUT_ART / "bow").mkdir(parents=True, exist_ok=True)
    sheets: dict[str, np.ndarray] = {}
    info = {"cell": [96, 96], "grip": [48, 48], "angles": BL.ANGLES, "step": BL.STEP, "columns": BL.COLUMNS, "states": {},
            "arrow": {"sheet": "bow/arrow.png", "len": ARROW_LEN},
            "about": "Run 09 A1: tools/pixellab/bow_clip.py. The ONE bow (bow_layer.py master), RotSprite offline. angle 0 = aim forward, clockwise on screen; cell k = angle k * step. nock = the string's pull point relative to the grip at angle 0"}
    for d in [0] + DRAWS + LONG_DRAWS:
        sn = state_name(d)
        sh = sheet_of(bow_master(d))
        assert set(np.unique(sh[..., 3]).tolist()) <= {0, 255}
        sheets[sn] = sh
        if only_set is None:
            Image.fromarray(sh, "RGBA").save(OUT_ART / "bow" / f"bow_{sn}.png")
        info["states"][sn] = {"sheet": f"bow/bow_{sn}.png", "draw": d}
    arrow_sh = sheet_of(arrow_master())
    if only_set is None:
        Image.fromarray(arrow_sh, "RGBA").save(OUT_ART / "bow" / "arrow.png")
        (OUT_DATA / "bow_layer.json").write_text(json.dumps(info, indent=1), encoding="utf-8")

    report: list[dict] = []
    cells_for_sheet: list[tuple[str, np.ndarray]] = []
    for clip, drawings in CLIPS.items():
        if only_set is not None and clip not in only_set:
            continue
        strip = np.zeros((CELL_H, CELL_W * len(drawings), 4), np.uint8)
        fist = np.zeros_like(strip)  # the bow hand's skin pixels only: drawn over the bow's grip in the game
        keys = []
        for i, (name, src, hold, kind) in enumerate(drawings):
            body = place(src)
            opt = CLIP_OPTS.get(clip, {})
            h = hands(body, opt.get("band", 0.45), opt.get("front", "right"))
            if opt.get("align_hand") and keys:  # Run 21 A (P2): a release drawing is placed so its bow fist sits on the full draw's fist (the
                # rear-foot anchor moved the whole air body up to 16 px between ticks of one shot); the bow hand holds still through the shot
                dx = int(keys[0]["x"]) - int(h["front"][0])
                dy = int(keys[0]["y"]) - int(h["front"][1])
                if dx or dy:
                    body = np.roll(np.roll(body, dy, axis=0), dx, axis=1)
                    h = hands(body, opt.get("band", 0.45), opt.get("front", "right"))
            if opt.get("align_body") and i > 0:  # Run 21 A (P2): laid on drawing 0's silhouette (the air release was drawn 7 px off: a body pop)
                dx, dy = best_shift(strip[:, 0:CELL_W, 3] == 255, body[..., 3] == 255)
                if dx or dy:
                    body = np.roll(np.roll(body, dy, axis=0), dx, axis=1)
                    h = hands(body, opt.get("band", 0.45), opt.get("front", "right"))
            strip[:, i * CELL_W:(i + 1) * CELL_W] = body
            b = pick_bow(h, kind, opt.get("base_k", 0), opt.get("lim"), opt.get("steepest", False), opt.get("long", False), opt.get("loose_k"))
            fist_px = [(x, y) for (x, y) in h["front_px"] if abs(x - h["front"][0]) <= 3 and abs(y - h["front"][1]) <= 3]
            key = {"lock": bool(opt.get("lock", False)), "frame": i, "name": name, "x": h["front"][0], "y": h["front"][1], "state": b["state"], "draw": b["draw"],
                   "angle_k": b["angle_k"], "arrow": b["arrow"], "nock_gap": b["gap"],
                   "back": [int(round(h["back"]["cx"])), int(round(h["back"]["cy"]))] if h["back"] else None,
                   "fist_px": [[int(x), int(y)] for (x, y) in fist_px]}
            keys.append(key)
            for (x, y) in fist_px:
                fist[y, i * CELL_W + x] = body[y, x]
            ys =np.nonzero(body[..., 3] == 255)[0]
            row = {"clip": clip, "i": i, "name": name, "body_h": int(ys.max() - ys.min() + 1), "leather": count(body, LEATHER),
                   "gold": count(body, GOLD), "nock_gap": b["gap"], "state": b["state"], "angle": round(b["angle_k"] * BL.STEP, 2) if b["angle_k"] < 16 else round(b["angle_k"] * BL.STEP - 360, 2)}
            report.append(row)
            cells_for_sheet.append((f"{clip}[{i}] {name} {b['state']} @{row['angle']}" + (f" gap {b['gap']}" if b["gap"] is not None else ""),
                                    composite(body, key, sheets, arrow_sh)))
        Image.fromarray(strip, "RGBA").save(OUT_ART / f"{clip}.png")
        Image.fromarray(fist, "RGBA").save(OUT_ART / "bow" / f"fist_{clip}.png")
        meta = {"cell": [CELL_W, CELL_H], "anchor": list(ANCHOR), "loop": False, "holds": [d[2] for d in drawings],
                "ticks": sum(d[2] for d in drawings), "clip": clip,
                "drawings": [{"name": d[0], "src": str(d[1].relative_to(ROOT)).replace("\\", "/"), "hold": d[2], "kind": d[3]} for d in drawings],
                "bow": [{k: v for k, v in key.items() if k != "fist_px"} for key in keys],
                "about": "Run 09 A1: tools/pixellab/bow_clip.py. bow[i]: the bow hand (x, y, cell px), draw state, angle step, nocked arrow, the nock's gap to the back hand"}
        (OUT_DATA / f"{clip}.json").write_text(json.dumps(meta, indent=1), encoding="utf-8")

    # 3x contact sheet
    K = 3
    W = 10 + len(cells_for_sheet) * ((CELL_W + 32) * K + 8)
    try:
        fnt = ImageFont.truetype("arial.ttf", 13)
    except OSError:
        fnt = ImageFont.load_default()
    sh = Image.new("RGBA", (max(W, 400), (CELL_H + 32) * K + 40), (18, 16, 26, 255))
    d = ImageDraw.Draw(sh)
    x = 10
    for lab, a in cells_for_sheet:
        im = Image.fromarray(a, "RGBA")
        im = im.resize((im.width * K, im.height * K), Image.NEAREST)
        bg = Image.new("RGBA", im.size, (46, 33, 77, 255))
        bg.alpha_composite(im)
        sh.paste(bg, (x, 10))
        d.text((x + 2, 10 + im.height + 4), lab, fill=(220, 220, 235, 255), font=fnt)
        x += im.width + 8
    sheet_dir = WIP if only_set is None else ROOT / "assets" / "wip" / "ranger_r21"
    sh.save(sheet_dir / "sheet_a1.png")
    (sheet_dir / "a1_measures.json").write_text(json.dumps(report, indent=1), encoding="utf-8")
    for r in report:
        print(r)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
