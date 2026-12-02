#!/usr/bin/env python3
"""Weapon layer painter (night 01, art lane): the Ferrum sword as its OWN layer in the same 64x64 cell as the body.

The bake rig renders the sword alone (id / normal / depth passes, `wa####_*` = Practice Blade, `wb####_*` = Kindled
Edge: the same blade plus one gold line, material id 13) next to the body passes (`f####_*`). This module paints the
sword with the same rules as the body (`bake_post.paint`: LIGHT, four tones from the normal, lit-side rim, one ink ring),
compares its depth with the body's to decide `weapon_front`, and cuts away the sword pixels the body hides.

  python tools/bake_weapon.py survey OUT.png dir [--every 1] [--scale 3]   contact sheet: body + sword, clip frame labels
"""
from __future__ import annotations

import argparse
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bake_post as bp  # noqa: E402

R = bp.R
INK = bp.INK
ICHOR_ID = 12  # the gold line: ichor_glow lights these pixels (weapon sheet ids; the id pass stores id x 20 in one byte)
GEM_ID = 11  # the crimson pommel gem
WEAPON_MAT_NAMES = {7: "steel", 4: "leather", 11: "ferrum_gem", 12: "ichor_line"}
W_TONES = {
    7: bp.TONES[7],
    4: bp.TONES[4],
    GEM_ID: [R["ferrum"][3], R["ferrum"][2], R["ferrum"][1], R["ferrum"][0]],
    ICHOR_ID: [R["ichor"][3], R["ichor"][2], R["ichor"][1], R["ichor"][0]],
}
W_RIM = {7: R["steel"][1], 4: R["hero_leather"][2], GEM_ID: R["ferrum"][1], ICHOR_ID: R["ichor"][1]}
# day 01: the Sagitta bow (its own ids in the weapon sheet): 9 lacquered limbs in the Sagitta teal, 10 the recurved tips
BOW_LIMB_ID, BOW_TIP_ID, BOW_STRING_ID, ARROW_ID = 9, 10, 8, 3
W_TONES[BOW_LIMB_ID] = [R["sagitta"][3], R["sagitta"][2], R["sagitta"][1], R["sagitta"][0]]
W_TONES[BOW_TIP_ID] = [R["steel"][3], R["steel"][2], R["steel"][1], R["steel"][0]]
W_RIM[BOW_LIMB_ID] = R["sagitta"][1]
W_RIM[BOW_TIP_ID] = R["steel"][1]
WEAPON_MAT_NAMES.update({BOW_LIMB_ID: "bow_limb", BOW_TIP_ID: "bow_tip", BOW_STRING_ID: "bow_string", ARROW_ID: "arrow"})
BOW_STRING = R["steel"][2]  # #b5b4d0: a 1 px light line reads on the dark coat and on the backgrounds
ARROW_SHAFT = R["bone"][1]  # #b8a58a
ARROW_HEAD = R["steel"][3]  # #f8f2e0
ARROW_FLETCH = R["sagitta"][2]  # #2ed0be
GRIP_PX = 5.0  # sword pixels this close to the grip centre always draw over the hand (the fist wraps the grip)


def steel_tone(v: float) -> int:
    """The blade reads as bright steel (review round 1: the body-rule thresholds left half of it in the coat's dark #4a4166):
    steel body #766c98 (index 2), lit side #b5b4d0 (1), a highlight edge #f8f2e0 (0), the dark #4a4166 (3) only as the shade band."""
    if v > 0.3:
        return 0
    if v > -0.40:
        return 1
    if v > -0.60:
        return 2
    return 3


def load_w(clip: str, i: int, tier: str):
    """Raw weapon passes of drawing i. tier = 'a' (Practice Blade) or 'b' (Kindled Edge)."""
    d = bp.BAKE / clip
    idp = bp._pad(np.asarray(Image.open(d / f"w{tier}{i:04d}_id.png").convert("RGBA")).astype(np.int32))
    nrm = bp._pad(np.asarray(Image.open(d / f"w{tier}{i:04d}_nrm.png").convert("RGB")).astype(np.float64))
    dep = bp._pad(np.asarray(Image.open(d / f"w{tier}{i:04d}_dep.png").convert("RGB")).astype(np.float64))
    alpha = idp[..., 3] > 127
    mat = np.where(alpha, np.rint(idp[..., 0] / 20.0).astype(np.int32), 0)
    n = nrm / 255.0 * 2.0 - 1.0
    z = (dep[..., 0] / 255.0 * 4.0 + 3.0) * bp.PX_PER_M
    return alpha, mat, n, z


def paint_weapon(clip: str, i: int, tier: str):
    """-> (RGBA image, material-id array, alpha before the ink ring, depth in px, ring mask). Alpha is 0 or 255."""
    alpha, mat, n, z = load_w(clip, i, tier)
    H, W = alpha.shape
    v = n @ bp.LIGHT
    tone = np.full((H, W), 3, np.int32)
    tone[v > 0.08] = 2
    tone[v > 0.42] = 1
    tone[v > 0.8] = 0
    out = np.zeros((H, W, 4), np.uint8)
    ys, xs = np.nonzero(alpha)
    for y, x in zip(ys, xs):
        m = int(mat[y, x])
        t = int(tone[y, x])
        if m == 7:
            t = steel_tone(float(v[y, x]))
        out[y, x, :3] = bp.hexrgb(W_TONES.get(m, W_TONES[7])[t])
        out[y, x, 3] = 255
    ring = np.zeros_like(alpha)
    ring[1:, :] |= alpha[:-1, :]
    ring[:-1, :] |= alpha[1:, :]
    ring[:, 1:] |= alpha[:, :-1]
    ring[:, :-1] |= alpha[:, 1:]
    ring &= ~alpha
    out[ring] = (*bp.hexrgb(INK), 255)
    for y, x in zip(*np.nonzero(ring)):
        best, bm = -2.0, 7
        for dy, dx in ((0, -1), (0, 1), (-1, 0), (1, 0)):
            yy, xx = y + dy, x + dx
            if 0 <= yy < H and 0 <= xx < W and alpha[yy, xx] and v[yy, xx] > best:
                best, bm = float(v[yy, xx]), int(mat[yy, xx])
        if best > bp.RIM_LIGHT and bm in W_RIM:
            out[y, x, :3] = bp.hexrgb(W_RIM[bm])
    return Image.fromarray(out, "RGBA"), mat, alpha, z, ring


def body_depth(clip: str, i: int):
    alpha, _mat, _part, _n, z = bp.load_passes(clip, i)
    return alpha, z


def layer(clip: str, i: int, tier: str, grip_xy: tuple[float, float], dx: int = 0, dy: int = 0):
    """The finished weapon layer of one drawing, shifted by (dx, dy) like the body drawing was.

    Returns (RGBA image, material-id array, weapon_front, info). Sword pixels the body hides are removed from the layer,
    so the layer can always be drawn in front (weapon_front True); when the sword is wholly behind the body it is kept
    whole and weapon_front is False (the layer then draws under the body and the body covers it)."""
    img, mat, alpha, z, ring = paint_weapon(clip, i, tier)
    balpha, bz = body_depth(clip, i)
    sword = alpha | ring
    both = sword & balpha
    # the body hides a sword pixel when it is clearly nearer to the camera (depth gap > 1.5 px) and not at the fist
    yy, xx = np.mgrid[0:alpha.shape[0], 0:alpha.shape[1]]
    near_grip = ((xx - grip_xy[0]) ** 2 + (yy - grip_xy[1]) ** 2) < GRIP_PX ** 2
    zw = np.where(alpha, z, 1e9)
    # ring pixels take the depth of the nearest sword pixel (dilate depth)
    zr = zw.copy()
    for ddy, ddx in ((0, -1), (0, 1), (-1, 0), (1, 0)):
        sh = np.roll(np.roll(zw, ddy, axis=0), ddx, axis=1)
        zr = np.minimum(zr, sh)
    zsw = np.where(alpha, z, np.where(ring, zr, 1e9))
    hidden = both & (bz < zsw - 1.5) & ~near_grip
    shown_over = both & ~hidden
    n_both = int(both.sum())
    front_share = 1.0 if n_both == 0 else float(shown_over.sum()) / n_both
    behind_all = n_both > 0 and front_share < 0.15
    arr = np.asarray(img).copy()
    mat = mat.copy()
    if not behind_all:
        arr[hidden] = 0
        mat[hidden] = 0
    if dx or dy:
        arr = np.roll(np.roll(arr, dy, axis=0), dx, axis=1)
        if dy > 0:
            arr[:dy] = 0
        mat = np.roll(np.roll(mat, dy, axis=0), dx, axis=1)
    info = {"overlap_px": n_both, "front_share": round(front_share, 2), "hidden_px": int(hidden.sum()), "px": int((arr[..., 3] > 0).sum())}
    return Image.fromarray(arr, "RGBA"), mat, (not behind_all), info


def _line(x0: int, y0: int, x1: int, y1: int) -> list[tuple[int, int]]:
    """Bresenham: every pixel of a 1 px line, both ends included."""
    pts = []
    dx, dy = abs(x1 - x0), -abs(y1 - y0)
    sx, sy = (1 if x0 < x1 else -1), (1 if y0 < y1 else -1)
    err = dx + dy
    while True:
        pts.append((x0, y0))
        if x0 == x1 and y0 == y1:
            return pts
        e2 = 2 * err
        if e2 >= dy:
            err += dy
            x0 += sx
        if e2 <= dx:
            err += dx
            y0 += sy


def _ipt(v) -> tuple[int, int]:
    return int(round(float(v[0]) - 0.5)), int(round(float(v[1]) - 0.5))


def bow_layer(clip: str, i: int, sock: dict, dx: int = 0, dy: int = 0):
    """The Sagitta bow layer of one drawing (day 01): the baked bow painted like the sword (layer()), plus the string as a 1 px
    line nock_top -> bow_string -> nock_bot (no ink ring), and the nocked arrow (shaft, white head, teal fletch) on drawings
    that carry an arrow_tip socket (the drawn ones). Same return shape as layer()."""
    img, mat, front, info = layer(clip, i, "a", (float(sock["bow_grip"][0]), float(sock["bow_grip"][1])))
    arr = np.asarray(img).copy()
    mat = mat.copy()
    H, W = mat.shape

    def put(p: tuple[int, int], col: str, mid: int) -> None:
        x, y = p
        if 0 <= x < W and 0 <= y < H:
            arr[y, x, :3] = bp.hexrgb(col)
            arr[y, x, 3] = 255
            mat[y, x] = mid

    top, mid_s, bot = _ipt(sock["nock_top"]), _ipt(sock["bow_string"]), _ipt(sock["nock_bot"])
    for p in _line(*top, *mid_s) + _line(*mid_s, *bot):
        put(p, BOW_STRING, BOW_STRING_ID)
    if "arrow_tip" in sock:
        tip = _ipt(sock["arrow_tip"])
        shaft = _line(*mid_s, *tip)
        for k, p in enumerate(shaft):
            put(p, ARROW_HEAD if k >= len(shaft) - 2 else ARROW_SHAFT, ARROW_ID)
        if len(shaft) > 3:  # one teal fletch pixel above and below the nock end
            fx, fy = shaft[1]
            put((fx, fy - 1), ARROW_FLETCH, ARROW_ID)
            put((fx, fy + 1), ARROW_FLETCH, ARROW_ID)
    if dx or dy:
        arr = np.roll(np.roll(arr, dy, axis=0), dx, axis=1)
        if dy > 0:
            arr[:dy] = 0
        mat = np.roll(np.roll(mat, dy, axis=0), dx, axis=1)
    info = dict(info)
    info["px"] = int((arr[..., 3] > 0).sum())
    return Image.fromarray(arr, "RGBA"), mat, front, info


def survey(out: Path, dirname: str, every: int, scale: int, tier: str = "b") -> None:
    import json
    socks = bp.load_sockets(dirname)
    n = len(socks["frames"])
    idx = list(range(0, n, every))
    cols = min(12, len(idx))
    rows = (len(idx) + cols - 1) // cols
    S = bp.CELL * scale
    SW = bp.CELL_W * scale
    sh = Image.new("RGBA", (cols * SW, rows * (S + 12)), (40, 38, 52, 255))
    d = ImageDraw.Draw(sh)
    for k, i in enumerate(idx):
        body, _ = bp.paint(dirname, i)
        g = socks["frames"][i].get("grip", socks["frames"][i]["hand_r"])
        w, _m, front, info = layer(dirname, i, tier, (g[0], g[1]))
        im = Image.new("RGBA", (bp.CELL_W, bp.CELL), (0, 0, 0, 0))
        if not front:
            im.alpha_composite(w)
        im.alpha_composite(body)
        if front:
            im.alpha_composite(w)
        cx, cy = (k % cols) * SW, (k // cols) * (S + 12)
        sh.alpha_composite(im.resize((SW, S), Image.NEAREST), (cx, cy + 12))
        cf = socks["clip_frames"][i] if "clip_frames" in socks else i
        wa = np.asarray(w)[..., 3] > 0
        ba = np.asarray(body)[..., 3] > 0
        edge = np.zeros((bp.CELL, bp.CELL_W), bool)
        edge[0, :] = edge[-1, :] = edge[:, 0] = edge[:, -1] = True
        clipped = bool((wa & edge).any() or (ba & edge).any())
        sk = socks["frames"][i]
        tipx, tipy = sk["weapon_tip"]
        d.text((cx + 2, cy), f"{i}: f{cf:g}" + ("" if front else " behind") + (" CLIP" if clipped else "") + f" tip {tipx - bp.ANCHOR[0]:.0f},{tipy - bp.ANCHOR[1]:.0f}", fill=(255, 120, 120, 255) if clipped else (240, 236, 228, 255))
    out.parent.mkdir(parents=True, exist_ok=True)
    sh.save(out)
    print(f"survey: {out} ({len(idx)} drawings)")


ANIMATIC = {
    "slash_1": "ferrum_combo/animatic_melee-sword-slash.png", "slash_2": "ferrum_combo/animatic_moves-sword-combo.png",
    "slash_3": "ferrum_combo/animatic_melee-double-slash.png", "air_slash": "ferrum_air_slash/animatic_melee-sword-slash.png",
    "up_slash": "ferrum_up_slash/animatic_melee-uppercut.png", "pogo_slash": "ferrum_pogo_slash/animatic_moves-ground-pound.png",
    "dash_slash": "ferrum_dash_slash/animatic_moves-dash-strike.png", "parry_ferrum": "combat_parry/animatic_impacts-shield-block.png",
}


BOW_MOVES = ["draw", "quick_shot", "heavy_shot", "air_draw", "air_quick", "air_heavy", "down_shot", "backstep_shot", "parry_sagitta"]


def strips(moves: list[str], tier: str = "ferrum_t2", scale: int = 4, out_root: str = "proofs/d1", kind: str = "ferrum") -> None:
    """<out_root>/ferrum_anim_<move>/strip_x4.png (every drawing with its hold, tags and sockets) and onion.png (all drawings
    over each other, the blade tip path drawn as a trail)."""
    import json
    meta = json.loads((bp.ROOT / "assets/approved/hero/hero_v2.json").read_text(encoding="utf-8"))
    for mv in moves:
        a = meta["animations"][mv]
        cw, ch = a["cell"]
        ax, ay = a["anchor"]
        base = bp.ROOT / "assets/approved/hero"
        body = Image.open(base / a["strip"]).convert("RGBA")
        wep = Image.open(base / a["weapon_strips"][tier]).convert("RGBA")
        n = a["frames"]
        per_row = 8
        rows = (n + per_row - 1) // per_row
        S, SW = ch * scale, cw * scale
        sh = Image.new("RGBA", (min(n, per_row) * SW, rows * (S + 16)), (40, 38, 52, 255))
        d = ImageDraw.Draw(sh)
        composed = []
        for k in range(n):
            dr = a["drawings"][k]
            cell = Image.new("RGBA", (cw, ch), (24, 22, 36, 255))
            fig = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
            b = body.crop((k * cw, 0, k * cw + cw, ch))
            w = wep.crop((k * cw, 0, k * cw + cw, ch))
            if not dr.get("weapon_front", True):
                fig.alpha_composite(w)
            fig.alpha_composite(b)
            if dr.get("weapon_front", True):
                fig.alpha_composite(w)
            composed.append(fig)
            cell.alpha_composite(fig)
            cx, cy = (k % per_row) * SW, (k // per_row) * (S + 16)
            sh.alpha_composite(cell.resize((SW, S), Image.NEAREST), (cx, cy + 16))
            d.line((cx, cy + 16 + ay * scale + scale // 2, cx + SW, cy + 16 + ay * scale + scale // 2), fill=(60, 220, 90, 140))
            marks = (("weapon_tip", (255, 230, 60)), ("weapon_base", (255, 80, 80)), ("chest", (90, 160, 255)), ("head", (120, 255, 255)), ("hand_l", (255, 150, 220)))                 if kind == "ferrum" else (("bow_string", (255, 230, 60)), ("bow_grip", (255, 80, 80)), ("hand_r", (255, 150, 220)), ("head", (120, 255, 255)))
            for name, col in marks:
                sx, sy = dr["sockets"][name]
                px, py = (sx + ax) * scale, (sy + ay) * scale
                d.rectangle((cx + px - 2, cy + 16 + py - 2, cx + px + 2, cy + 16 + py + 2), fill=col + (255,))
            tags = ",".join(t for t in dr["tags"] if t != "plant")
            d.text((cx + 3, cy + 2), f"{k}  x{dr['hold']}t  {tags}", fill=(240, 236, 228, 255))
        out_dir = bp.ROOT / out_root / f"{kind}_anim_{mv}"
        out_dir.mkdir(parents=True, exist_ok=True)
        sh.save(out_dir / "strip_x4.png")
        # onion skin: every drawing at a low alpha (proof image only, never game art), the tip path as a yellow trail
        on = Image.new("RGBA", (cw, ch), (24, 22, 36, 255))
        for k, fig in enumerate(composed):
            arr = np.asarray(fig).copy()
            arr[..., 3] = (arr[..., 3] > 0) * (70 if k < n - 1 else 255)
            on.alpha_composite(Image.fromarray(arr, "RGBA"))
        on = on.resize((cw * 6, ch * 6), Image.NEAREST)
        od = ImageDraw.Draw(on)
        trail = "weapon_tip" if kind == "ferrum" else "bow_string"  # the bow's trail is the string hand's path
        pts = [((dr["sockets"][trail][0] + ax) * 6, (dr["sockets"][trail][1] + ay) * 6) for dr in a["drawings"]]
        od.line(pts, fill=(255, 230, 60, 255), width=3)
        for k, (px, py) in enumerate(pts):
            od.ellipse((px - 5, py - 5, px + 5, py + 5), outline=(255, 230, 60, 255), width=2)
            od.text((px + 6, py - 6), str(k), fill=(255, 255, 255, 255))
        od.line((0, ay * 6 + 3, cw * 6, ay * 6 + 3), fill=(60, 220, 90, 160))
        on.save(out_dir / "onion_tip_trail.png")
        print("strips:", out_dir.relative_to(bp.ROOT), n, "drawings")


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("mode", choices=["survey", "strips", "bowstrips"])
    ap.add_argument("out", nargs="?", default="")
    ap.add_argument("dir", nargs="?", default="")
    ap.add_argument("--every", type=int, default=1)
    ap.add_argument("--scale", type=int, default=3)
    a = ap.parse_args()
    if a.mode == "bowstrips":  # day 01: the Sagitta moves (bow layer), proofs/d1/sagitta_anim_<move>/
        strips([m for m in BOW_MOVES if not a.out or m in a.out.split(",")], tier="sagitta", out_root=a.dir or "proofs/d1", kind="sagitta")
        return 0
    if a.mode == "strips":
        strips([m for m in ANIMATIC if not a.out or m in a.out.split(",")], out_root=a.dir or "proofs/d1")
        return 0
    survey(Path(a.out), a.dir, a.every, a.scale)
    return 0


if __name__ == "__main__":
    sys.exit(main())
