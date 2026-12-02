#!/usr/bin/env python3
"""Paint baked 3D passes into pixelfx-style hero sprites (kickoff 8.2, session 02 brief).

Input  : C:/Users/gaige/calamity-bake/out/<clip>/f####_{id,nrm,dep}.png + sockets.json
         (rendered at final size: 48 px = 1.8 m, no anti-aliasing)
Rules copied from tools/pixelfx/src/core/rig.js `finish()`:
  - LIGHT = unit(-0.55, 0.72, 0.5); tone = 0 if v>0.8, 1 if >0.42, 2 if >0.08, else 3
  - far-side limbs one tone darker (here: pixels well behind the body's middle depth)
  - a lone pixel of a tone with no like neighbour on the same part takes its neighbours' tone
  - where two parts meet: ink if one stands in front (depth gap > 2.2 px), else a soft seam
  - one clean outer ink line around the silhouette
Colours come only from art/palette.json master ramps; alpha is 0 or 255.

Modes:
  sheet : python tools/bake_post.py sheet <clip> [--every 5]      contact sheet of painted frames (pick drawings)
  pack  : python tools/bake_post.py pack tools/hero_picks.json   strip + JSON into assets/wip/hero/
"""
from __future__ import annotations

import argparse
import math
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent


def write_lf(path: Path, text: str) -> None:
    """Files written from Python keep LF line endings on Windows."""
    path.write_bytes(text.replace(chr(13) + chr(10), chr(10)).encode("utf-8"))


BAKE = Path("C:/Users/gaige/calamity-bake/out")
PX_PER_M = 48.0 / 1.8
LIGHT = np.array([-0.55, 0.72, 0.5]) / np.linalg.norm([-0.55, 0.72, 0.5])
CELL = 64  # cell height (and the width of the old 64 x 64 renders)
CELL_W = 80  # day 01: the hero cell is 80 wide so forward blades are not forced down; 8 px more on each side
ANCHOR = (40, 61)  # the feet pixel in the 80 x 64 cell (was 32, 61)

PAL = json.loads((ROOT / "art/palette.json").read_text(encoding="utf-8"))
R = PAL["ramps"]
INK = R["outline"][0]
# material id -> four tones, light to dark (all from the master 32)
TONES = {
    1: [R["hero_skin"][2], R["hero_skin"][1], R["hero_skin"][1], R["hero_skin"][0]],                 # skin
    2: [R["hero_cloth"][2], R["hero_cloth"][2], R["hero_cloth"][1], R["hero_cloth"][1]],             # coat: dark academy jacket, mid-tones #2e2742 / #4a4166 (night 01 readability fix)
    3: [R["hero_cloth"][2], R["hero_cloth"][1], R["hero_cloth"][1], R["hero_cloth"][1]],             # pants: one step darker than the coat
    4: [R["hero_leather"][2], R["hero_leather"][1], R["hero_leather"][0], R["outline"][1]],          # leather: boots, belts, flap
    5: [R["hero_cloth"][1], R["outline"][1], R["outline"][1], R["outline"][0]],                      # hair: black-navy fill (#2e2742 lit, #1a1526, #0b0912), cool lit rim (RIM[5])
    6: [INK, INK, INK, INK],                                                                           # eyes
    7: [R["steel"][3], R["steel"][2], R["steel"][1], R["steel"][0]],                                  # metal
    9: [R["ichor"][1], R["ichor"][1], R["ichor"][0], R["ichor"][0]],                                  # gold trim: ichor lower steps (cloth, not emissive)
    10: [R["hero_leather"][2], R["hero_leather"][1], R["hero_leather"][1], R["hero_leather"][0]],    # satchel: brown
    11: [R["hero_skin"][2], R["hero_leather"][2], R["hero_leather"][2], R["hero_leather"][1]],       # wraps: skin and leather tones, never white
}
# lit-side rim (night 01, one rule for every character): the outline pixels next to a body pixel whose normal
# faces the light take this lighter dark of the material's ramp instead of ink
RIM = {
    1: R["hero_skin"][1], 2: R["hero_cloth"][3], 3: R["hero_cloth"][3], 4: R["hero_leather"][2],
    5: R["hero_cloth"][2], 6: INK, 7: R["steel"][1], 9: R["ichor"][1], 10: R["hero_leather"][2], 11: R["hero_leather"][2],
}
# outline on the shadow side: cloth and pants edges take a lighter dark so the silhouette does not dissolve into the ground
SHADOW_RING = {2: R["hero_cloth"][2], 3: R["hero_cloth"][2]}
# skin and hair read one step brighter than the geometry says (the face looks away from the light, but the hero's
# face must read): added to n . LIGHT before the tone bands
AMBIENT = {1: 0.5, 5: 0.12, 10: 0.2, 11: 0.2}
HEAD_R_PX = 10.5  # skin this close to the head socket never goes to the shadow step (no dark band under the hair)
RIM_LIGHT = 0.45  # n . LIGHT above this = the edge faces the light
HAIR_RIM_ID = 12  # outline pixels that take the hair rim: the awakened shader treats them as hair
HAIR_CROWN_MIN_W = 4  # hair rows narrower than this above the first wide row are spike tips; they are trimmed (height 48 body + head, idle <= 50)
MAT_NAMES = {12: "hair_rim", 1: "skin", 2: "coat", 3: "pants", 4: "leather", 5: "hair", 6: "eyes", 7: "metal", 8: "hair_streak", 9: "gold_trim", 10: "satchel", 11: "wraps"}


def hexrgb(h: str) -> tuple[int, int, int]:
    return int(h[1:3], 16), int(h[3:5], 16), int(h[5:7], 16)


HEAD_PX: dict = {}


def head_px(clip: str) -> None:
    """Cache the head socket (pixels) of every baked frame of a clip."""
    if clip in HEAD_PX:
        return
    try:
        socks = load_sockets(clip)
        HEAD_PX[clip] = {k: tuple(f["head"]) for k, f in enumerate(socks["frames"])}
    except Exception:
        HEAD_PX[clip] = {}


def pad_x(width: int) -> int:
    """Columns added on the left of a render so it sits centred in the CELL_W cell (8 for the old 64 px renders, 0 for 80)."""
    return max(0, (CELL_W - int(width)) // 2)


def _pad(arr: np.ndarray) -> np.ndarray:
    """Widen a render to CELL_W, centred (the rig's figure centre stays on the anchor column)."""
    px = pad_x(arr.shape[1])
    if arr.shape[1] >= CELL_W:
        return arr
    widths = [(0, 0), (px, CELL_W - arr.shape[1] - px)] + [(0, 0)] * (arr.ndim - 2)
    return np.pad(arr, widths)


def load_sockets(clip: str) -> dict:
    """sockets.json of a baked clip with x moved into the CELL_W cell (renders 64 px wide get +8)."""
    socks = json.loads((BAKE / clip / "sockets.json").read_text())
    w = int(socks.get("cell_w", socks.get("cell", CELL)))
    px = pad_x(w)
    if px:
        for f in socks["frames"]:
            for v in f.values():
                v[0] = round(float(v[0]) + px, 1)
    return socks


def load_passes(clip: str, i: int):
    d = BAKE / clip
    idp = _pad(np.asarray(Image.open(d / f"f{i:04d}_id.png").convert("RGBA")).astype(np.int32))
    nrm = _pad(np.asarray(Image.open(d / f"f{i:04d}_nrm.png").convert("RGB")).astype(np.float64))
    dep = _pad(np.asarray(Image.open(d / f"f{i:04d}_dep.png").convert("RGB")).astype(np.float64))
    alpha = idp[..., 3] > 127
    mat = np.where(alpha, np.rint(idp[..., 0] / 20.0).astype(np.int32), 0)
    part = np.where(alpha, idp[..., 1].astype(np.int32), 0)  # bake rig v2: G byte = part id
    n = nrm / 255.0 * 2.0 - 1.0
    depth_px = (dep[..., 0] / 255.0 * 4.0 + 3.0) * PX_PER_M
    return alpha, mat, part, n, depth_px


def trim_crown(alpha: np.ndarray, mat: np.ndarray) -> np.ndarray:
    """Cut the hair spike tips that stand above the first wide hair row (narrower than HAIR_CROWN_MIN_W px)."""
    hair = (mat == 5) & alpha
    widths = hair.sum(axis=1)
    wide = np.nonzero(widths >= HAIR_CROWN_MIN_W)[0]
    if wide.size == 0:
        return alpha
    crown = int(wide.min())
    out = alpha.copy()
    out[:crown][hair[:crown]] = False
    return out


def paint(clip: str, i: int) -> tuple[Image.Image, np.ndarray]:
    head_px(clip)
    alpha, mat, part, n, z = load_passes(clip, i)
    alpha = trim_crown(alpha, mat)
    mat = np.where(alpha, mat, 0)  # trimmed spike pixels leave the material sheet too
    mat_out = mat.copy()
    H, W = alpha.shape
    v = n @ LIGHT
    vb = v.copy()
    for m_id, bias in AMBIENT.items():
        vb[mat == m_id] += bias
    tone = np.full((H, W), 3, np.int32)
    tone[vb > 0.08] = 2
    tone[vb > 0.42] = 1
    tone[vb > 0.8] = 0
    # the face and the exposed brow stay in a lit skin step (the darkest skin step read as a visor under the hair)
    try:
        hx, hy = HEAD_PX.get(clip, {}).get(i, (None, None))
    except Exception:
        hx = None
    if hx is not None:
        yy, xx = np.mgrid[0:H, 0:W]
        near = (mat == 1) & (((xx - hx) ** 2 + (yy - (hy - 3.5)) ** 2) < HEAD_R_PX ** 2)
        tone[near] = np.minimum(tone[near], 2)
    # far-side limbs one tone darker: well behind the body's middle depth
    body = alpha & np.isin(mat, [2, 3])
    if body.any():
        mid = np.median(z[body])
        far = alpha & (z > mid + 3.0) & np.isin(mat, [1, 2, 3, 4])
        tone[far] = np.minimum(3, tone[far] + 1)
    # lone pixel clean-up (two passes), per part
    for _ in range(2):
        new = tone.copy()
        for y in range(H):
            for x in range(W):
                if not alpha[y, x] or mat[y, x] == 6:
                    continue
                votes = [0, 0, 0, 0]
                same = False
                for dy, dx in ((0, -1), (0, 1), (-1, 0), (1, 0)):
                    yy, xx = y + dy, x + dx
                    if 0 <= yy < H and 0 <= xx < W and alpha[yy, xx] and part[yy, xx] == part[y, x]:
                        votes[tone[yy, xx]] += 1
                        same |= tone[yy, xx] == tone[y, x]
                if not same and max(votes) > 0:
                    new[y, x] = int(np.argmax(votes))
        tone = new
    out = np.zeros((H, W, 4), np.uint8)
    for y in range(H):
        for x in range(W):
            if alpha[y, x]:
                out[y, x, :3] = hexrgb(TONES.get(int(mat[y, x]), TONES[2])[tone[y, x]])
                out[y, x, 3] = 255
    # seams and ink where two parts meet (the far pixel takes the mark)
    marks: dict[tuple[int, int], str] = {}
    for y in range(H):
        for x in range(W):
            if not alpha[y, x]:
                continue
            for dy, dx in ((0, 1), (1, 0)):
                yy, xx = y + dy, x + dx
                if yy >= H or xx >= W or not alpha[yy, xx] or part[yy, xx] == part[y, x]:
                    continue
                if {int(mat[y, x]), int(mat[yy, xx])} == {1, 5}:
                    continue  # hair against skin: the colours already separate them; a mark drew a dark band under the hair
                far = (y, x) if z[y, x] > z[yy, xx] else (yy, xx)
                dz = abs(z[y, x] - z[yy, xx])
                if dz > 2.2:
                    marks[far] = INK
                elif far not in marks:
                    m = int(mat[far])
                    if m != int(mat[(yy, xx) if far == (y, x) else (y, x)]):
                        # skin never takes the dark maroon mark (it read as a dark band at the jaw and neck)
                        marks[far] = TONES[1][2] if m == 1 else TONES.get(m, TONES[2])[3]
    for (y, x), c in marks.items():
        out[y, x, :3] = hexrgb(c)
    # one clean outer line (outside the silhouette, 4-neighbour ring): ink, or the lit-side rim where the
    # neighbouring body pixel faces the light
    ring = np.zeros_like(alpha)
    ring[1:, :] |= alpha[:-1, :]
    ring[:-1, :] |= alpha[1:, :]
    ring[:, 1:] |= alpha[:, :-1]
    ring[:, :-1] |= alpha[:, 1:]
    ring &= ~alpha
    out[ring] = (*hexrgb(INK), 255)
    ys, xs = np.nonzero(ring)
    for y, x in zip(ys, xs):
        best, bm = -2.0, 0
        for dy, dx in ((0, -1), (0, 1), (-1, 0), (1, 0)):
            yy, xx = y + dy, x + dx
            if 0 <= yy < H and 0 <= xx < W and alpha[yy, xx] and v[yy, xx] > best:
                best, bm = float(v[yy, xx]), int(mat[yy, xx])
        if best > RIM_LIGHT and bm in RIM:
            out[y, x, :3] = hexrgb(RIM[bm])
            if bm == 5:
                mat_out[y, x] = HAIR_RIM_ID  # the hair's lit rim is hair for the awakened recolour
        elif bm in SHADOW_RING:
            out[y, x, :3] = hexrgb(SHADOW_RING[bm])
    eye = face_eye(mat, i, clip)
    if eye is not None:
        out[eye[1], eye[0], :3] = hexrgb(INK)
        mat_out[eye[1], eye[0]] = 6  # the eye pixel is eyes for the awakened recolour (faint gold)
    return Image.fromarray(out, "RGBA"), mat_out


def face_eye(mat: np.ndarray, i: int, clip: str):
    """One ink pixel for the eye: on the face skin patch near the head socket."""
    hp = HEAD_PX.get(clip, {}).get(i)
    if hp is None:
        return None
    hx, hy = hp
    skin = (mat == 1)
    ys, xs = np.nonzero(skin)
    keep = [(y, x) for y, x in zip(ys, xs) if (x - hx) ** 2 + (y - (hy - 3.5)) ** 2 < HEAD_R_PX ** 2 and y < hy + 1.5]
    if not keep:
        return None
    r0 = min(y for y, _ in keep)
    rows = sorted({y for y, _ in keep})
    ry = r0 + 1 if len(rows) >= 3 else r0
    xr = [x for y, x in keep if y == ry]
    if not xr:
        return None
    return (max(xr) - 1 if len(xr) > 2 else max(xr), ry)


def sheet(clip: str, every: int, scale: int = 4) -> Path:
    socks = load_sockets(clip)
    n = len(socks["frames"])
    idx = list(range(0, n, every))
    cols = min(10, len(idx))
    rows = (len(idx) + cols - 1) // cols
    S = CELL * scale
    SW = CELL_W * scale
    sh = Image.new("RGBA", (cols * SW, rows * (S + 12)), (40, 38, 52, 255))
    d = ImageDraw.Draw(sh)
    for k, i in enumerate(idx):
        img, _ = paint(clip, i)
        cx, cy = (k % cols) * SW, (k // cols) * (S + 12)
        sh.alpha_composite(img.resize((SW, S), Image.NEAREST), (cx, cy + 12))
        d.text((cx + 2, cy), f"{clip} f{i}", fill=(240, 236, 228, 255))
        for name, col in (("feet", (60, 220, 90)), ("hand_r", (255, 80, 80)), ("weapon_tip", (255, 220, 60)), ("head", (90, 160, 255))):
            px, py = socks["frames"][i][name]
            d.rectangle((cx + px * scale - 1, cy + 12 + py * scale - 1, cx + px * scale + 1, cy + 12 + py * scale + 1), fill=col + (255,))
        d.line((cx, cy + 12 + 60 * scale, cx + SW, cy + 12 + 60 * scale), fill=(60, 220, 90, 120))
    out = ROOT / f"proofs/p2_hero/sheet_{clip}.png"
    out.parent.mkdir(parents=True, exist_ok=True)
    sh.save(out)
    print(f"sheet: {out.relative_to(ROOT)} ({len(idx)} frames)")
    return out


def _entry(e):
    """A pick is a frame index, or {"i" | "at": ..., "dx", "dy", "tags", "hold"}; "at" = a 60 fps clip frame number."""
    return e if isinstance(e, dict) else {"i": int(e)}


RUN_PX_F = 4.0  # ground speed of the run cycle (240 px/s) in px per tick


def _run_planted(raw: list, hold_list: list[int], top_foot: float) -> list[bool]:
    """Run drawings with a foot that is on the floor AND stands still on it for two drawings in a row (<= 1 px of slide
    against the ground speed). A foot that only passes through the floor row (swing, toe-off) is not planted."""
    n = len(raw)

    def still(k: int, j: int, foot: str) -> bool:
        a, b = raw[k][4][foot], raw[j][4][foot]
        if min(a[1], b[1]) < top_foot - 1.5:
            return False
        return abs((b[0] - a[0]) + RUN_PX_F * hold_list[k]) <= 1.0

    res = []
    for k in range(n):
        res.append(any(still(k, (k + 1) % n, f) or still((k - 1) % n, k, f) for f in ("foot_l", "foot_r")))
    return res


def write_bow_files(picks: dict, wcells: dict, wframes: list, widx: dict) -> None:
    """Day 01: assets/wip/weapons/sagitta.png (the bow layer, one look for both tiers) and sagitta.json, one 80 x 64 cell per
    Sagitta drawing in the order of `frames` (the same cell and anchor as the body drawing)."""
    n = len(wcells["a"])
    cols = min(ATLAS_COLS, n)
    rows = (n + cols - 1) // cols
    out_dir = ROOT / picks.get("weapon_out_dir", "assets/wip/weapons")
    out_dir.mkdir(parents=True, exist_ok=True)
    atlas = Image.new("RGBA", (CELL_W * cols, CELL * rows), (0, 0, 0, 0))
    for k, c in enumerate(wcells["a"]):
        atlas.paste(c, ((k % cols) * CELL_W, (k // cols) * CELL))
    atlas.save(out_dir / "sagitta.png")
    meta = {
        "schema": 1, "type": "sagitta", "cell": [CELL_W, CELL], "anchor": list(ANCHOR), "atlas_cols": cols, "count": n,
        "tiers": {"1": {"name": "Sagitta", "strip": "sagitta.png"}, "2": {"name": "Sagitta", "strip": "sagitta.png"}},
        "material_ids": {"9": "bow_limb", "10": "bow_tip", "4": "leather", "8": "bow_string", "3": "arrow"},
        "index": widx, "frames": wframes,
        "source": "calamity-bake recurve bow (low-poly limbs rebuilt per drawing, bent by the draw), painted by tools/bake_weapon.py "
                  "with the body rules; the string is a 1 px line through bow_string, the nocked arrow is drawn on drawn drawings",
    }
    write_lf(out_dir / "sagitta.json", json.dumps(meta, indent=1))
    print(f"weapon layer: {n} bow drawings -> {out_dir.relative_to(ROOT)}")


def write_weapon_files(picks: dict, wcells: dict, wmat: list, wframes: list, widx: dict) -> None:
    """assets/wip/weapons/ferrum_t1.png (Practice Blade), ferrum_t2.png (Kindled Edge), ferrum_t2_matid.png and ferrum.json.
    One 80 x 64 cell per Ferrum drawing, in the order of `frames` (the same cell and anchor as the body drawing)."""
    n = len(wcells["a"])
    cols = min(ATLAS_COLS, n)
    rows = (n + cols - 1) // cols
    out_dir = ROOT / picks.get("weapon_out_dir", "assets/wip/weapons")
    out_dir.mkdir(parents=True, exist_ok=True)
    for tier, fname in (("a", "ferrum_t1.png"), ("b", "ferrum_t2.png")):
        atlas = Image.new("RGBA", (CELL_W * cols, CELL * rows), (0, 0, 0, 0))
        for k, c in enumerate(wcells[tier]):
            atlas.paste(c, ((k % cols) * CELL_W, (k // cols) * CELL))
        atlas.save(out_dir / fname)
    ids = Image.new("L", (CELL_W * cols, CELL * rows), 0)
    for k, m in enumerate(wmat):
        ids.paste(Image.fromarray((m * 20).astype(np.uint8), "L"), ((k % cols) * CELL_W, (k // cols) * CELL))
    ids.save(out_dir / "ferrum_t2_matid.png")
    meta = {
        "schema": 1, "type": "ferrum", "cell": [CELL_W, CELL], "anchor": list(ANCHOR), "atlas_cols": cols, "count": n,
        "tiers": {
            "1": {"name": "Practice Blade", "strip": "ferrum_t1.png"},
            "2": {"name": "Kindled Edge", "strip": "ferrum_t2.png", "matid": "ferrum_t2_matid.png", "ichor_id": 12},
        },
        "material_ids": {"7": "steel", "4": "leather", "11": "ferrum_gem", "12": "ichor_line"},
        "index": widx, "frames": wframes,
        "source": "calamity-bake sword (low-poly blade, guard, grip, pommel), painted by tools/bake_weapon.py with the body rules",
    }
    write_lf(out_dir / "ferrum.json", json.dumps(meta, indent=1))
    write_lf(out_dir / "ferrum_t2_matid.json", json.dumps({
        "exempt": "pixel-ok: material-id map (value = id x 20) for the ichor_glow shader (the gold line of the Kindled Edge); never drawn on screen",
        "cell": [CELL_W, CELL]}, indent=1))
    print(f"weapon layer: {n} drawings x 2 tiers -> {out_dir.relative_to(ROOT)}")


ANCHOR_X = ANCHOR[0]
REST_FEET_X = ANCHOR_X - 2.0  # the guard stance's feet.x in the cell (HeroVisual.REST_FEET_DX = -2 from the anchor)
ATLAS_COLS = 25  # 25 x 80 = 2000 px: the lint budget is 2048 wide


def comp_x_for(feet_x_cell: float) -> int:
    """How many px HeroVisual moves an attack drawing back so its feet stay where the guard stance's feet are in world space
    (round half away from zero like GDScript roundf, capped at 24 px)."""
    v = REST_FEET_X - feet_x_cell
    r = int(math.copysign(math.floor(abs(v) + 0.5), v))
    return max(-24, min(24, r))


def pack(picks_path: Path) -> None:
    """Strip + JSON for every animation in the picks file (night 01 schema: holds, ticks, tick_to_frame, drawings,
    sockets, tags; the v1 keys frame_names / sockets / animations / anim_fps / loop stay for old readers)."""
    picks = json.loads(picks_path.read_text(encoding="utf-8"))
    frames_meta, sockets, cells, ids = [], {}, [], []
    anims_idx: dict[str, list[int]] = {}
    holds: dict[str, list[int]] = {}
    drawings: dict[str, list[dict]] = {}
    tags: dict[str, list[str]] = {}
    # weapon layers per type (day 01: ferrum = the sword, two tiers a / b; sagitta = the bow, one look in "a")
    WT = ("ferrum", "sagitta")
    wcells_t: dict[str, dict[str, list]] = {t: {"a": [], "b": []} for t in WT}
    wmat_t: dict[str, list] = {t: [] for t in WT}
    wframes_t: dict[str, list[dict]] = {t: [] for t in WT}
    widx_t: dict[str, dict[str, list[int]]] = {t: {} for t in WT}
    for anim, spec in picks["anims"].items():
        anims_idx[anim] = list(range(len(frames_meta), len(frames_meta) + len(spec["frames"])))
        raw = []
        for e in spec["frames"]:
            e = _entry(e)
            clip = e.get("clip", spec["clip"])
            socks = load_sockets(clip)
            clip_frames = socks.get("clip_frames", list(range(len(socks["frames"]))))
            i = e["i"] if "i" in e else int(np.argmin([abs(float(c) - float(e["at"])) for c in clip_frames]))
            img, mat = paint(clip, i)
            sock = {key: list(v) for key, v in socks["frames"][i].items()}
            e["_clip"], e["_cf"] = clip, clip_frames[i]
            raw.append([e, i, img, mat, sock, (0, 0), None])
        mode = spec.get("ground", "anim")
        bottoms = [int(np.nonzero((np.asarray(r[2])[..., 3] > 0).any(axis=1))[0].max()) for r in raw]
        const_dy = 60 - max(bottoms) if mode == "anim" else 0
        lowfoot = []
        for r, bot in zip(raw, bottoms):
            e, i, img, mat, sock = r[:5]
            dy = int(e.get("dy", 0)) + (60 - bot if mode == "each" else const_dy)
            dx = int(e.get("dx", 0))
            if spec.get("weapon") == "ferrum":  # the fist is the grip: hand_r and cast_r sit on the sword's grip centre (the bone is the wrist, 2 px behind it)
                for hk in ("hand_r", "cast_r"):
                    sock[hk] = list(sock["weapon_base"])
            if spec.get("weapon") == "ferrum":  # the sword layer of this drawing (night 01): painted in the same cell, shifted like the body
                import bake_weapon as bw
                grip = sock.get("grip", sock["hand_r"])
                r[6] = {t: bw.layer(e.get("clip", spec["clip"]), i, t, (grip[0], grip[1]), dx, dy) for t in ("a", "b")}
            elif spec.get("weapon") == "sagitta":  # day 01: the bow layer (the bake already put hand_l on bow_grip, hand_r on the drawn string)
                import bake_weapon as bw
                bl = bw.bow_layer(e.get("clip", spec["clip"]), i, sock, dx, dy)
                r[6] = {"a": bl, "b": bl}
            r[5] = (dx, dy)
            if dy or dx:
                arr = np.roll(np.roll(np.asarray(img), dy, axis=0), dx, axis=1)
                if dy > 0:
                    arr[:dy] = 0
                img = Image.fromarray(arr, "RGBA")
                mat = np.roll(np.roll(mat, dy, axis=0), dx, axis=1)
                for v in sock.values():
                    v[0] = round(v[0] + dx, 1)
                    v[1] = round(v[1] + dy, 1)
            # sockets stay inside the cell (the weapon tip is a forearm guess until the weapon layer exists)
            sock = {key: [min(max(v[0], 0.0), CELL_W - 1.0), min(max(v[1], 0.0), CELL - 1.0)] for key, v in sock.items()}
            r[2], r[3], r[4] = img, mat, sock
            lowfoot.append(max(sock["foot_l"][1], sock["foot_r"][1]))
        top_foot = max(lowfoot)
        holds[anim] = [int(_entry(r[0]).get("hold", spec.get("hold", 2))) for r in raw] if "holds" not in spec else [int(h) for h in spec["holds"]]
        drawings[anim] = []
        run_planted = _run_planted(raw, holds[anim], top_foot) if anim == "run" else []
        for k, r in enumerate(raw):
            e, i, img, mat, sock = r[:5]
            # awakened streak: a 1 px line down the front of the hair (id 8) in the upper hair rows
            hair_rows = np.nonzero((mat == 5).any(axis=1))[0]
            if hair_rows.size:
                top, bot = int(hair_rows.min()), int(hair_rows.max())
                for y in range(top, top + max(1, int((bot - top + 1) * 0.6))):
                    xs = np.nonzero(mat[y] == 5)[0]
                    if xs.size:
                        mat[y, int(xs.max())] = 8
            name = f"{anim}_{k}"
            frames_meta.append(name)
            cells.append(img)
            ids.append(Image.fromarray((mat * 20).astype(np.uint8), "L"))
            sockets[name] = sock
            t = list(e.get("tags", []))
            planted = lowfoot[k] >= top_foot - 1.5 and spec.get("ground", "anim") != "none"
            if anim == "run":
                planted = run_planted[k]  # a run foot is planted only if it holds still on the ground for two drawings
            if planted:
                t.append("plant")
            tags[name] = t
            dd = {"i": anims_idx[anim][k], "name": name, "src_clip": e["_clip"], "src_frame": e["_cf"],
                  "hold": holds[anim][k], "sockets": sock, "tags": t}
            if "rig_shift" in e:  # day 01: the rig's own figure shift (0 = drawn in place); HeroVisual moves the figure back by it
                dd["_rig_shift"] = int(e["rig_shift"])
            if r[6] is not None:
                wl = r[6]
                wtype = str(spec["weapon"])
                wcells, wmat, wframes, widx = wcells_t[wtype], wmat_t[wtype], wframes_t[wtype], widx_t[wtype]
                dd["weapon_front"] = bool(wl["a"][2])
                dd["weapon_atlas"] = len(wcells["a"])
                wframes.append({"anim": anim, "i": k, "atlas": len(wcells["a"]), "weapon_front": bool(wl["a"][2]),
                                "weapon_tip": sock["weapon_tip"], "weapon_base": sock["weapon_base"], "px": wl["a"][3]["px"],
                                "overlap_px": wl["a"][3]["overlap_px"], "hidden_px": wl["a"][3]["hidden_px"]})
                widx.setdefault(anim, []).append(len(wcells["a"]))
                wcells["a"].append(wl["a"][0])
                wcells["b"].append(wl["b"][0])
                wmat.append(wl["b"][1])
            drawings[anim].append(dd)
    cols = min(ATLAS_COLS, len(cells))
    rows = (len(cells) + cols - 1) // cols
    strip = Image.new("RGBA", (CELL_W * cols, CELL * rows), (0, 0, 0, 0))
    idstrip = Image.new("L", (CELL_W * cols, CELL * rows), 0)
    for k, (c, m) in enumerate(zip(cells, ids)):
        strip.paste(c, ((k % cols) * CELL_W, (k // cols) * CELL))
        idstrip.paste(m, ((k % cols) * CELL_W, (k // cols) * CELL))
    out_dir = ROOT / picks["out_dir"]
    out_dir.mkdir(parents=True, exist_ok=True)
    stem = picks["name"]
    strip.save(out_dir / f"{stem}.png")
    idstrip.save(out_dir / f"{stem}_matid.png")
    if wcells_t["ferrum"]["a"]:
        write_weapon_files(picks, wcells_t["ferrum"], wmat_t["ferrum"], wframes_t["ferrum"], widx_t["ferrum"])
    if wcells_t["sagitta"]["a"]:
        write_bow_files(picks, wcells_t["sagitta"], wframes_t["sagitta"], widx_t["sagitta"])
    ticks = {a: int(sum(h)) for a, h in holds.items()}
    t2f = {a: [k for k, h in enumerate(hs) for _ in range(h)] for a, hs in holds.items()}
    strips_dir = out_dir / f"{stem}_strips"
    strips_dir.mkdir(exist_ok=True)
    write_lf(strips_dir / ".gdignore", "per-animation strips are for tools (motion_check); the game uses the atlas" + chr(10))
    anim_dicts: dict[str, dict] = {}
    for a, idxs in anims_idx.items():
        one = Image.new("RGBA", (CELL_W * len(idxs), CELL), (0, 0, 0, 0))
        for k, gi in enumerate(idxs):
            one.paste(cells[gi], (k * CELL_W, 0))
        one.save(strips_dir / f"{a}.png")
        wstrips: dict[str, str] = {}
        wkind = next((t for t in WT if a in widx_t[t]), "")
        tiers_out = (("a", "ferrum_t1"), ("b", "ferrum_t2")) if wkind == "ferrum" else (("a", "sagitta"),)
        if wkind:  # per-animation weapon strips (tools only): the Practice Blade and the Kindled Edge (or the bow) in the same cells
            for tier, tname in tiers_out:
                wone = Image.new("RGBA", (CELL_W * len(idxs), CELL), (0, 0, 0, 0))
                for k, wi in enumerate(widx_t[wkind][a]):
                    wone.paste(wcells_t[wkind][tier][wi], (k * CELL_W, 0))
                wone.save(strips_dir / f"{a}_w_{tname}.png")
                wstrips[tname] = f"{stem}_strips/{a}_w_{tname}.png"
        dr = []
        for k, d in enumerate(drawings[a]):
            dd = dict(d)
            dd.pop("_rig_shift", None)
            dd["sockets"] = {sn: [round(v[0] - ANCHOR[0], 1), round(v[1] - ANCHOR[1], 1)] for sn, v in d["sockets"].items()}
            dd["i"] = k
            dr.append(dd)
        # the folder lint (tools/pixel_lint.py) reads from/to as an animation and checks the feet baseline on it:
        # list only the animations whose feet really stay on one row (running, flying and lying ones are not feet-planted)
        bots = [int(np.nonzero((np.asarray(cells[gi])[..., 3] > 0).any(axis=1))[0].max()) for gi in idxs]
        planted_anim = max(bots) - min(bots) <= 1
        lint = {"from": idxs[0], "to": idxs[-1]} if (planted_anim and len(idxs) > 1) else {}
        if wstrips:
            for d, src in zip(dr, drawings[a]):  # the world-space offset HeroVisual applies (motion_check and the fx/hit fits use it)
                if "_rig_shift" in src:
                    d["comp_x"] = -int(src["_rig_shift"])  # day 01: in place, the rig did not shift the figure, so 0
                else:
                    d["comp_x"] = comp_x_for(float(d["sockets"]["feet"][0]) + float(ANCHOR_X))
        anim_dicts[a] = {
            **lint, "strip": f"{stem}_strips/{a}.png", "cell": [CELL_W, CELL], "anchor": list(ANCHOR), "frames": len(idxs),
            "first": idxs[0], "indices": idxs, "loop": bool(picks["anims"][a].get("loop", False)),
            "ticks": ticks[a], "holds": holds[a], "tick_to_frame": t2f[a], "drawings": dr,
            **({"weapon_strips": wstrips, "weapon": wkind} if wstrips else {}),
        }
    meta = {
        "schema": 2, "cell": [CELL_W, CELL], "anchor": list(ANCHOR), "fps": 60, "px_per_body": 48, "atlas_cols": cols,
        "frame_names": frames_meta, "sockets": sockets, "tags": tags,
        "animations": anim_dicts, "anim_index": anims_idx,
        "anim_fps": {a: round(60.0 * len(holds[a]) / max(1, ticks[a]), 2) for a in holds},
        "loop": {a: bool(s.get("loop", False)) for a, s in picks["anims"].items()},
        "notes": {a: s["note"] for a, s in picks["anims"].items() if "note" in s},
        "material_ids": {str(k): v for k, v in MAT_NAMES.items()}, "matid_strip": f"{stem}_matid.png (value = id x 20)",
        "source": "calamity-bake (Quaternius CC0 parts + UAL clips), painted by tools/bake_post.py with pixelfx rig.js rules + lit-side rim",
        "picks": {a: {"clip": s["clip"], "frames": s["frames"]} for a, s in picks["anims"].items()},
    }
    write_lf(out_dir / f"{stem}.json", json.dumps(meta, indent=1))
    write_lf(out_dir / f"{stem}_matid.json", json.dumps({
        "exempt": "pixel-ok: material-id map (value = id x 20) for runtime recolour (hair glow, Ichor cracks); never drawn on screen",
        "cell": [CELL_W, CELL]}, indent=1))
    print(f"pack: {len(cells)} drawings, {len(holds)} animations -> {out_dir.relative_to(ROOT)}/{stem}.png")


def promote(picks_path: Path) -> int:
    """Lint the packed strip in assets/wip/hero and copy it to assets/approved/hero only if clean."""
    import shutil
    import subprocess
    picks = json.loads(picks_path.read_text(encoding="utf-8"))
    src = ROOT / picks["out_dir"]
    stem = picks["name"]
    r = subprocess.run([sys.executable, str(ROOT / "tools/pixel_lint.py"), str(src / f"{stem}.png"), str(src / f"{stem}_matid.png")],
                       capture_output=True, text=True)
    print(r.stdout.strip())
    if r.returncode != 0:
        print("promote: lint failed, left in", src)
        return 1
    dst = ROOT / "assets/approved/hero"
    dst.mkdir(parents=True, exist_ok=True)
    for f in (f"{stem}.png", f"{stem}.json", f"{stem}_matid.png", f"{stem}_matid.json"):
        shutil.copy(src / f, dst / f)
    if (src / f"{stem}_strips").is_dir():
        shutil.copytree(src / f"{stem}_strips", dst / f"{stem}_strips", dirs_exist_ok=True)
    print("promote: copied to", dst.relative_to(ROOT))
    wsrc = ROOT / picks.get("weapon_out_dir", "assets/wip/weapons")
    if (wsrc / "ferrum.json").exists():
        r = subprocess.run([sys.executable, str(ROOT / "tools/pixel_lint.py"), str(wsrc / "ferrum_t1.png"), str(wsrc / "ferrum_t2.png"),
                            str(wsrc / "ferrum_t2_matid.png")], capture_output=True, text=True)
        print(r.stdout.strip())
        if r.returncode != 0:
            print("promote: weapon lint failed, left in", wsrc)
            return 1
        wdst = ROOT / "assets/approved/weapons"
        wdst.mkdir(parents=True, exist_ok=True)
        for f in ("ferrum_t1.png", "ferrum_t2.png", "ferrum_t2_matid.png", "ferrum_t2_matid.json", "ferrum.json"):
            shutil.copy(wsrc / f, wdst / f)
        print("promote: copied to", wdst.relative_to(ROOT))
    if (wsrc / "sagitta.json").exists():  # day 01: the bow layer
        r = subprocess.run([sys.executable, str(ROOT / "tools/pixel_lint.py"), str(wsrc / "sagitta.png")], capture_output=True, text=True)
        print(r.stdout.strip())
        if r.returncode != 0:
            print("promote: bow lint failed, left in", wsrc)
            return 1
        wdst = ROOT / "assets/approved/weapons"
        wdst.mkdir(parents=True, exist_ok=True)
        for f in ("sagitta.png", "sagitta.json"):
            shutil.copy(wsrc / f, wdst / f)
        print("promote: bow copied to", wdst.relative_to(ROOT))
    return 0


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("mode", choices=["sheet", "pack", "promote"])
    ap.add_argument("target")
    ap.add_argument("--every", type=int, default=5)
    a = ap.parse_args()
    if a.mode == "sheet":
        sheet(a.target, a.every)
    elif a.mode == "pack":
        pack(Path(a.target))
    else:
        return promote(Path(a.target))
    return 0


if __name__ == "__main__":
    sys.exit(main())
