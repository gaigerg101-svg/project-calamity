#!/usr/bin/env python3
"""Run 16 lane B, Step 0: sockets and the region mask of the Run 15 fall tumble (assets/hero_fall_r15/fall_tumble.png).

  python -I tools/r16b/tumble_sockets.py            writes the sockets, the mask and the wings proof sheet

Run 15 redrew the tumble (a sprawled key turned 8 x 45 degrees by RotSprite, tools/r15/tumble_r15.py), so it no longer shares the approved
strip's sockets and the Seraph Wings had no back socket to sit on. The existing socket chain (tools/paperdoll/sockets_masks.py) reads an
upright body; a body turning head over heels has no "top" or "rear edge". So: the chain's own labels and sockets are taken on the KEY
drawing (upright: assets/wip/hero_pixellab/r15/keys/tumble0_costume.png), and each socket and each region is carried through the same
turn and the same crop as the drawing itself, then snapped to the nearest opaque pixel of the strip the game draws.

Writes  data/anim/hero_pl/sockets/fall_tumble_r15_sockets_ext.json   (PaperDoll.load_index reads "*_sockets_ext.json": explicit strip + mask paths)
        assets/hero_fall_r15/masks/fall_tumble.png                      (the dye regions, same colours as data/anim/hero_pl/sockets/regions.json)
        proofs/r16b/step0/tumble_wings_3x.png                           (the lead's sheet: the wings on every drawing, sockets as dots)
"""
from __future__ import annotations

import json
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "pixellab"))
sys.path.insert(0, str(ROOT / "tools" / "paperdoll"))
from r13_tumble_lag import lagged, hard  # noqa: E402
import sockets_masks as sm  # noqa: E402

KEY = ROOT / "assets" / "wip" / "hero_pixellab" / "r15" / "keys" / "tumble0_costume.png"
STRIP = ROOT / "assets" / "hero_fall_r15" / "fall_tumble.png"
MASK = ROOT / "assets" / "hero_fall_r15" / "masks" / "fall_tumble.png"
OUT = ROOT / "data" / "anim" / "hero_pl" / "sockets" / "fall_tumble_r15_sockets_ext.json"
PROOF = ROOT / "proofs" / "r16b" / "step0"
PAD = 96
N, STEP = 8, 45.0


def nearest_opaque(alpha: np.ndarray, x: float, y: float, radius: int = 10) -> list[int]:
    h, w = alpha.shape
    best, bd = None, 1e9
    for yy in range(max(0, int(y) - radius), min(h, int(y) + radius + 1)):
        for xx in range(max(0, int(x) - radius), min(w, int(x) + radius + 1)):
            if alpha[yy, xx]:
                d = (xx - x) ** 2 + (yy - y) ** 2
                if d < bd:
                    best, bd = [xx, yy], d
    if best is None:
        raise SystemExit("no opaque pixel near (%s, %s)" % (x, y))
    return best


def rot(px: float, py: float, cx: float, cy: float, deg: float) -> tuple[float, float]:
    a = math.radians(deg)
    dx, dy = px - cx, py - cy
    return cx + dx * math.cos(a) - dy * math.sin(a), cy + dx * math.sin(a) + dy * math.cos(a)


def main() -> int:
    key_im = Image.open(KEY).convert("RGBA")
    key = np.array(key_im)
    o = (PAD - 64) // 2
    big = np.zeros((PAD, PAD, 4), np.uint8)
    big[o:o + 64, o:o + 64] = key
    src = hard(big)
    ys, xs = np.nonzero(src[..., 3] == 255)
    cx, cy = int(round(float(xs.mean()))), int(round(float(ys.mean())))  # the same centre lagged() turns about
    frames = lagged(big, N, STEP, lag=0.0)
    info = json.loads((ROOT / "data" / "anim" / "hero_pl" / "fall_tumble.json").read_text(encoding="utf-8-sig"))
    cw, ch = info["cell"]
    strip = np.array(Image.open(STRIP).convert("RGBA"))
    assert strip.shape[1] == cw * N, "the strip is not %d drawings" % N

    # the chain's own labels and sockets, on the upright key
    reg, facts = sm.label_drawing(key_im, "full")
    key_sock = sm.sockets_of(reg, facts, "full", None, None)
    key_alpha = key[..., 3] > 0
    labelled = [(x, y, reg[y][x]) for y in range(64) for x in range(64) if reg[y][x]]
    lab_xy = np.array([(x + o, y + o) for x, y, _ in labelled], float)
    lab_r = [r for _, _, r in labelled]
    print("key sockets:", key_sock)

    drawings = []
    offs = []
    signs = []
    for k in range(N):
        im = Image.fromarray(frames[k], "RGBA")
        b = im.getbbox()
        bx, by = (b[0] + b[2]) // 2, (b[1] + b[3]) // 2
        x0, y0 = bx - cw // 2, by - ch // 2 - 2  # tumble_r15.py's crop
        offs.append((x0, y0))
        cell = strip[:, k * cw:(k + 1) * cw]
        alpha = cell[..., 3] > 0
        same = np.array(im.crop((x0, y0, x0 + cw, y0 + ch)))[..., 3] > 0
        assert (same == alpha).all(), "drawing %d: the strip is not what tumble_r15.py makes from the key (re-run it first)" % k
        # which way RotSprite turns: the sign that lands the key's pixels on the drawing
        best_sign, best_hit = 1.0, -1
        for sign in (1.0, -1.0):
            hit = 0
            for (px, py) in lab_xy[::7]:
                qx, qy = rot(px, py, cx, cy, sign * k * STEP)
                ix, iy = int(round(qx)) - x0, int(round(qy)) - y0
                if 0 <= ix < cw and 0 <= iy < ch and alpha[iy, ix]:
                    hit += 1
            if hit > best_hit:
                best_sign, best_hit = sign, hit
        signs.append((best_sign, best_hit, len(lab_xy[::7])))
        deg = best_sign * k * STEP
        row: dict = {"i": k}
        for name in sm.SOCKETS:
            if name not in key_sock:
                continue
            qx, qy = rot(key_sock[name][0] + o, key_sock[name][1] + o, cx, cy, deg)
            row[name] = nearest_opaque(alpha, qx - x0, qy - y0)
        boots = 0
        row["boots_px"] = boots
        row["feet_show"] = False  # head over heels: no drawing stands on its feet (same as the Run 13 tumble)
        drawings.append(row)
    print("turn sign per drawing (sign, key pixels landed / sampled):", signs)

    doc = {
        "about": "Run 16 B Step 0 (tools/r16b/tumble_sockets.py): the Run 15 fall tumble's sockets per drawing, cell px, facing right; taken on the upright key "
                 "and carried through the same 45-degree turns as the drawing. '_sockets_ext' files name their strip and mask by full res path.",
        "clip": "fall_tumble",
        "cell_size": [cw, ch],
        "strips": {
            "hero_fall_r15/fall_tumble": {
                "dir": "",
                "strip": "res://assets/hero_fall_r15/fall_tumble.png",
                "drawings": drawings,
            }
        },
    }
    OUT.write_text(json.dumps(doc, indent=1), encoding="utf-8")

    # ---- the lead's sheet: wings behind every drawing at its back socket (fold and glide), and the sockets as dots
    g = json.loads((ROOT / "data" / "anim" / "hero_pl" / "gear" / "seraph_wings.json").read_text(encoding="utf-8"))
    wing = Image.open(ROOT / "assets" / "approved" / "hero_pl" / "gear" / "seraph_wings.png").convert("RGBA")
    wcw, wch = g["cell"]
    rx, ry = g["root"]
    cells = [wing.crop((i * wcw, 0, (i + 1) * wcw, wch)) for i in range(wing.size[0] // wcw)]
    an = g["anims"]
    LX, TY, TW, TH = 44, 28, cw + 60, ch + 52  # room for the spread wing left of and above the body
    BG = (26, 21, 38, 255)
    sc = 3

    def sheet(name: str, title: str, tiles: list) -> None:
        per = 4
        out = Image.new("RGBA", (TW * per * sc, 14 + TH * sc * ((len(tiles) + per - 1) // per)), (30, 30, 36, 255))
        ImageDraw.Draw(out).text((2, 1), title, fill=(230, 230, 230, 255))
        for j, t in enumerate(tiles):
            out.paste(t.resize((TW * sc, TH * sc), Image.NEAREST), ((j % per) * TW * sc, 14 + (j // per) * TH * sc))
        PROOF.mkdir(parents=True, exist_ok=True)
        out.convert("RGB").save(PROOF / name)

    for label, pose in (("fold", an["fold"]["frames"][0]), ("glide", an["glide"]["frames"][0])):
        tiles = []
        for k in range(N):
            body = Image.fromarray(strip[:, k * cw:(k + 1) * cw], "RGBA")
            bx, by = drawings[k]["back"]
            t = Image.new("RGBA", (TW, TH), BG)
            layer = Image.new("RGBA", (TW, TH), (0, 0, 0, 0))
            layer.paste(cells[pose], (bx - rx + LX, by - ry + TY), cells[pose])
            t.alpha_composite(layer)
            t.alpha_composite(body, (LX, TY))
            tiles.append(t)
        sheet("tumble_wings_%s_3x.png" % label, "R15 fall tumble, Seraph Wings (%s) behind each drawing, root on the back socket, 3x" % label, tiles)
    tiles = []
    for k in range(N):
        t = Image.new("RGBA", (TW, TH), BG)
        t.alpha_composite(Image.fromarray(strip[:, k * cw:(k + 1) * cw], "RGBA"), (LX, TY))
        for sn in sm.SOCKETS:
            if sn in drawings[k]:
                t.putpixel((LX + drawings[k][sn][0], TY + drawings[k][sn][1]), sm.SOCK_COL[sn])
        tiles.append(t)
    sheet("tumble_sockets_3x.png", "sockets: back magenta, head yellow, foot_l green, foot_r orange (3x)", tiles)
    print("wrote", OUT, PROOF)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
