"""Run 09 B1: sockets and dye regions on every hero drawing (the paper doll's data). Pure Python + Pillow, no Godot.

For every hero strip the game draws (full clips, the legs / upper layer cuts, the upper action clips' aim strips) it writes:
  * a region mask, same size and cells as the strip: assets/approved/hero_pl/masks/<strip path>.png
    one palette colour per region (REGION_HEX below), alpha 0 where the drawing is empty, 255 elsewhere;
  * sockets per drawing, cell px (facing right): data/anim/hero_pl/sockets/<clip>_sockets.json (full and upper clips) and
    data/anim/hero_pl/sockets/layers_sockets.json (the layer cuts). hand, hand_back, back, head, foot_l (rear boot), foot_r (front boot).
    A socket that the drawing does not show (no feet on an upper cut) is absent. Every socket is an opaque pixel of the drawing.

Labels come from the idle key's colours plus position (Run 09 brief, "The one new method"):
  outline (golem_char, night)                   -> other (never dyed)
  skin colours (desire_gold, golem_ivory, ...)  -> skin
  in the bottom 10 px of the body, the bottom BOOT_H px of each column that reaches that band -> boots (cloth + leather)
  cloth (golem_slate, dusk) in the head band    -> hair; leather in the head band -> skin (the face)
  cloth below the hip line / on a legs cut      -> trousers; above it -> coat
  leather_tan -> trim; leather_mid / leather_dark -> leather

Usage:  python tools/paperdoll/sockets_masks.py            (writes masks + sockets, prints a summary)
        python tools/paperdoll/sockets_masks.py --sheets   (also the lead's contact sheets in proofs/r9/b1/)
"""
from __future__ import annotations

import json
import os
import random
import sys

from PIL import Image, ImageDraw

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
CLIP_DIR = os.path.join(ROOT, "data", "anim", "hero_pl")
STRIP_DIR = os.path.join(ROOT, "assets", "approved", "hero_pl")
MASK_DIR = os.path.join(STRIP_DIR, "masks")
SOCK_OUT = os.path.join(CLIP_DIR, "sockets")  # a sub-folder: the clip globbers (hero_pl_visual, r7_b1, sword_floor) read only the top level
PROOF_DIR = os.path.join(ROOT, "proofs", "r9", "b1")
NOT_CLIPS = {"layers", "upper_clips", "sword"}

OUTLINE = {"#23202b", "#1a1526", "#0b0912"}
CLOTH = {"#4a4e5c", "#2e2742"}
LEATHER_TAN = {"#9c6a42"}
LEATHER = {"#6b4230", "#3b221f"}
SKIN = {"#b08d57", "#d9cbb0", "#b8a58a", "#c07a62", "#f4eee0", "#7a3f48", "#efb893"}

REGIONS = ["boots", "coat", "trousers", "skin", "hair", "leather", "trim", "other"]
# one art/palette.json master colour per region (the mask is data, but it stays on the palette like every approved image)
REGION_HEX = {
    "boots": "#e0314a", "coat": "#5b47c9", "trousers": "#14808a", "skin": "#efb893",
    "hair": "#ffc934", "leather": "#9c6a42", "trim": "#2ed0be", "other": "#1a1526",
}
HEAD_H = 11      # px: the head band from the top of an upright body
BOOT_BAND = 10   # px: boots live in the bottom 10 px of the body (brief)
TURNING = ("fall_tumble.png",)  ## Run 13 B: clips that turn head over heels (RotSprite of a curled body): no drawing has its feet at the bottom, whatever its shape
BOOT_H = 7       # px: a boot is at most this tall above the column's lowest pixel (idle key: rows 53..59)
SOLE_SLACK = 2   # px: a boot column comes down to within this of its sole
HIP_SHARE = 0.62  # the hip line, as a share of the body height from the top
SOCKETS = ["hand", "hand_back", "back", "head", "foot_l", "foot_r"]


def hexof(p: tuple) -> str:
    return "#%02x%02x%02x" % p[:3]


def rgb(h: str) -> tuple:
    return (int(h[1:3], 16), int(h[3:5], 16), int(h[5:7], 16), 255)


def load_json(path: str) -> dict:
    with open(path, encoding="utf-8-sig") as f:
        return json.load(f)


# ---------------------------------------------------------------- the strips the game draws
def strip_index() -> list[dict]:
    """[{key, png (relative to STRIP_DIR), cell, anchor, kind (full | legs | up | upper), clip, dir, sword}]"""
    out: list[dict] = []
    for fn in sorted(os.listdir(CLIP_DIR)):
        if not fn.endswith(".json") or fn.endswith("_sockets.json"):
            continue
        clip = fn[:-5]
        if clip in NOT_CLIPS:
            continue
        info = load_json(os.path.join(CLIP_DIR, fn))
        if "cell" not in info or "anchor" not in info:
            continue
        if "dirs" in info:
            for d, png in info["dirs"].items():
                if os.path.exists(os.path.join(STRIP_DIR, png)):
                    out.append({"key": png[:-4], "png": png, "cell": info["cell"], "anchor": info["anchor"], "kind": "upper",
                                "clip": clip, "dir": d, "sword": [], "tips": info.get("tips", {}).get(d, [])})
        elif "holds" in info and os.path.exists(os.path.join(STRIP_DIR, clip + ".png")):
            out.append({"key": clip, "png": clip + ".png", "cell": info["cell"], "anchor": info["anchor"], "kind": "full",
                        "clip": clip, "dir": "", "sword": info.get("sword", []), "tips": []})
    lay = load_json(os.path.join(CLIP_DIR, "layers.json")).get("clips", {})
    for key, info in lay.items():
        png = "layers/%s.png" % key
        if os.path.exists(os.path.join(STRIP_DIR, png)):
            out.append({"key": "layers/" + key, "png": png, "cell": info["cell"], "anchor": info["anchor"],
                        "kind": "legs" if info.get("layer") == "legs" else "up", "clip": info.get("clip", key), "dir": "",
                        "sword": [], "tips": []})
    return out


# ---------------------------------------------------------------- one drawing
def label_drawing(img: Image.Image, kind: str) -> tuple[list[list[str]], dict]:
    """Region of every pixel (None = empty) and facts about the drawing (bbox, boot columns)."""
    w, h = img.size
    px = img.load()
    hexes = [[hexof(px[x, y]) if px[x, y][3] else None for x in range(w)] for y in range(h)]
    ys = [y for y in range(h) for x in range(w) if hexes[y][x]]
    xs = [x for y in range(h) for x in range(w) if hexes[y][x]]
    reg: list[list] = [[None] * w for _ in range(h)]
    if not ys:
        return reg, {"empty": True}
    y0, y1, x0, x1 = min(ys), max(ys), min(xs), max(xs)
    bh, bw = y1 - y0 + 1, x1 - x0 + 1
    upright = bw <= int(bh * 1.3)
    has_head = kind in ("full", "up", "upper")
    has_feet = kind in ("full", "legs") and upright
    hip = y0 + int(round(bh * HIP_SHARE)) if kind == "full" else (-1 if kind == "legs" else h + 1)
    # boots: the bottom BOOT_H px of every column whose lowest pixel is in the bottom band of the body
    boot = [[False] * w for _ in range(h)]
    boot_cols: dict[int, int] = {}
    if has_feet:
        # columns whose lowest pixel is in the bottom band, grouped into runs; each run's lowest pixel is a sole. A boot is the columns
        # of its run that come down to within SOLE_SLACK px of that sole (a sloping shin's columns stop higher), BOOT_H px tall from the sole.
        band: dict[int, int] = {}
        for x in range(w):
            col = [y for y in range(h) if hexes[y][x]]
            if col and max(col) >= y1 - (BOOT_BAND - 1):
                band[x] = max(col)
        runs: list[list[int]] = []
        for x in sorted(band):
            if runs and x == runs[-1][-1] + 1:
                runs[-1].append(x)
            else:
                runs.append([x])
        feet_runs = []
        for r in runs:
            sole = max(band[x] for x in r)
            near = [x for x in r if band[x] >= sole - SOLE_SLACK]
            groups: list[list[int]] = []  # the columns near the sole, split where a gap opens (two boots under one coat)
            for x in near:
                if groups and x == groups[-1][-1] + 1:
                    groups[-1].append(x)
                else:
                    groups.append([x])
            for cols in groups:
                gs = max(band[x] for x in cols)
                # a boot carries its leather sole or strap; a coat tail that hangs into the band without one is not a boot
                leather = sum(1 for x in cols for y in range(gs - BOOT_H + 1, gs + 1) if hexes[y][x] in LEATHER or hexes[y][x] in LEATHER_TAN)
                if leather >= 1 or len(cols) <= 12:  # some boots are all cloth: a narrow run is a boot too
                    feet_runs.append((gs, cols))
        feet_runs.sort(key=lambda t: -t[0])
        for sole, cols in feet_runs[:2]:  # two boots at most: the two lowest
            if len(cols) > 12:  # both boots side by side in one run: each half keeps its own sole
                halves = [cols[: len(cols) // 2], cols[len(cols) // 2:]]
            else:
                halves = [cols]
            for hc in halves:
                hs = max(band[x] for x in hc)
                for x in hc:
                    for y in range(hs - BOOT_H + 1, band[x] + 1):
                        if hexes[y][x]:
                            boot[y][x] = True
                    boot_cols[x] = band[x]
    for y in range(h):
        for x in range(w):
            c = hexes[y][x]
            if c is None:
                continue
            if c in OUTLINE:
                r = "other"
            elif c in SKIN:
                r = "skin"
            elif boot[y][x] and (c in CLOTH or c in LEATHER or c in LEATHER_TAN):
                r = "boots"
            elif has_head and y < y0 + HEAD_H and upright:
                r = "hair" if c in CLOTH else "skin"
            elif c in CLOTH:
                r = "trousers" if y >= hip else "coat"
            elif c in LEATHER_TAN:
                r = "trim"
            elif c in LEATHER:
                r = "leather"
            else:
                r = "other"
            reg[y][x] = r
    return reg, {"empty": False, "bbox": [x0, y0, x1, y1], "upright": upright, "boot_cols": boot_cols, "hexes": hexes}


def _nearest_opaque(hexes: list, x: int, y: int) -> list[int]:
    h, w = len(hexes), len(hexes[0])
    best, bd = None, 1e9
    for yy in range(max(0, y - 8), min(h, y + 9)):
        for xx in range(max(0, x - 8), min(w, x + 9)):
            if hexes[yy][xx]:
                d = (xx - x) ** 2 + (yy - y) ** 2
                if d < bd:
                    best, bd = [xx, yy], d
    return best if best else [x, y]


def sockets_of(reg: list, facts: dict, kind: str, sword_key: dict | None, tip: list | None) -> dict:
    if facts.get("empty"):
        return {}
    hexes = facts["hexes"]
    x0, y0, x1, y1 = facts["bbox"]
    bh = y1 - y0 + 1
    h, w = len(reg), len(reg[0])
    out: dict = {}
    has_head = kind in ("full", "up", "upper")
    # feet: the boot columns, grouped into runs; the rear run is foot_l, the front run foot_r (facing right)
    cols = sorted(facts["boot_cols"])
    if cols:
        runs: list[list[int]] = [[cols[0]]]
        for x in cols[1:]:
            if x == runs[-1][-1] + 1:
                runs[-1].append(x)
            else:
                runs.append([x])
        runs = [r for r in runs if len(r) >= 2] or runs
        if len(runs) == 1 and len(runs[0]) >= 12:  # two boots touching: split the run in the middle
            r = runs[0]
            runs = [r[: len(r) // 2], r[len(r) // 2:]]
        def foot(run: list[int]) -> list[int]:
            cx = run[len(run) // 2]
            return [cx, facts["boot_cols"][cx]]
        out["foot_l"] = foot(runs[0])
        out["foot_r"] = foot(runs[-1])
    if has_head:
        top = [x for x in range(w) for y in range(y0, min(h, y0 + 3)) if hexes[y][x]]
        hx = int(round(sum(top) / len(top))) if top else (x0 + x1) // 2
        col = [y for y in range(h) if hexes[y][hx]]
        out["head"] = [hx, min(col) + 1 if col and min(col) + 1 < h and hexes[min(col) + 1][hx] else (min(col) if col else y0)]
        # back: the rear edge of the torso at the shoulder blades (facing right the back is on the left)
        by = y0 + int(round(bh * 0.30)) if kind == "full" else y0 + int(round(bh * 0.45 if kind == "up" else 0.42))
        by = min(max(by, y0), h - 1)
        band = [x for y in range(y0 + int(bh * 0.2), min(h, y0 + int(bh * 0.5) + 1)) for x in range(w)
                if hexes[y][x] and reg[y][x] in ("coat", "leather", "trim", "hair")]
        cx = int(round(sum(band) / len(band))) if band else (x0 + x1) // 2
        row = hexes[by]
        if not row[cx]:
            cands = [x for x in range(w) if row[x]]
            cx = min(cands, key=lambda x: abs(x - cx)) if cands else cx
        bx = cx
        while bx - 1 >= 0 and row[bx - 1]:
            bx -= 1
        out["back"] = [bx + 1 if bx + 1 < w and row[bx + 1] else bx, by]
        # hands: the sword key's hand on the sword clips; else the skin clusters below the head band
        skin = [(x, y) for y in range(min(h, y0 + HEAD_H), h) for x in range(w) if reg[y][x] == "skin"]
        clusters: list[list] = []
        seen: set = set()
        sk = set(skin)
        for p in skin:
            if p in seen:
                continue
            stack, cl = [p], []
            seen.add(p)
            while stack:
                q = stack.pop()
                cl.append(q)
                for dx in (-1, 0, 1):
                    for dy in (-1, 0, 1):
                        n = (q[0] + dx, q[1] + dy)
                        if n in sk and n not in seen:
                            seen.add(n)
                            stack.append(n)
            clusters.append(cl)
        cents = [[int(round(sum(p[0] for p in c) / len(c))), int(round(sum(p[1] for p in c) / len(c)))] for c in clusters if len(c) >= 2]
        if sword_key is not None:
            out["hand"] = _nearest_opaque(hexes, int(sword_key["x"]), int(sword_key["y"]))
        elif tip:
            out["hand"] = _nearest_opaque(hexes, int(round(tip[0])), int(round(tip[1])))
        elif cents:
            out["hand"] = max(cents, key=lambda c: c[0])
        if "hand" in out:
            far = [c for c in cents if abs(c[0] - out["hand"][0]) + abs(c[1] - out["hand"][1]) > 4]
            out["hand_back"] = min(far, key=lambda c: c[0]) if far else list(out["hand"])
        for k in ("hand", "hand_back"):
            if k in out:
                out[k] = _nearest_opaque(hexes, out[k][0], out[k][1])
    return out


# ---------------------------------------------------------------- the whole set
def build(write: bool = True) -> dict:
    idx = strip_index()
    report = {"strips": 0, "drawings": 0, "feet_drawings": 0, "boots_found": 0, "no_boots": [], "sockets_off_body": [], "by_key": {}}
    clip_files: dict[str, dict] = {}
    layer_file: dict = {"about": "Run 09 B1 (tools/paperdoll/sockets_masks.py): sockets of the layer cuts, cell px, facing right", "strips": {}}
    for s in idx:
        im = Image.open(os.path.join(STRIP_DIR, s["png"])).convert("RGBA")
        cw, ch = int(s["cell"][0]), int(s["cell"][1])
        n = im.size[0] // cw
        mask = Image.new("RGBA", im.size, (0, 0, 0, 0))
        mp = mask.load()
        drawings = []
        sword_by_frame = {int(k["frame"]): k for k in s["sword"]}
        for i in range(n):
            cell = im.crop((i * cw, 0, (i + 1) * cw, ch))
            reg, facts = label_drawing(cell, s["kind"])
            tip = s["tips"][i] if i < len(s["tips"]) else None
            so = sockets_of(reg, facts, s["kind"], sword_by_frame.get(i), tip)
            boots = sum(1 for row in reg for r in row if r == "boots")
            feet = s["kind"] in ("full", "legs") and bool(facts.get("upright")) and os.path.basename(s["png"]) not in TURNING
            if feet:
                report["feet_drawings"] += 1
                if boots > 0:
                    report["boots_found"] += 1
                else:
                    report["no_boots"].append("%s#%d" % (s["key"], i))
            for k, p in so.items():
                if not (0 <= p[0] < cw and 0 <= p[1] < ch) or cell.getpixel((p[0], p[1]))[3] == 0:
                    report["sockets_off_body"].append("%s#%d:%s" % (s["key"], i, k))
            row = {"i": i}
            row.update(so)
            row["boots_px"] = boots
            row["feet_show"] = feet
            if feet and boots:
                row["ankle_y"] = min(y for y in range(ch) for x in range(cw) if reg[y][x] == "boots")
            drawings.append(row)
            for y in range(ch):
                for x in range(cw):
                    if reg[y][x]:
                        mp[i * cw + x, y] = rgb(REGION_HEX[reg[y][x]])
        report["strips"] += 1
        report["drawings"] += n
        report["by_key"][s["key"]] = {"kind": s["kind"], "clip": s["clip"], "dir": s["dir"], "drawings": drawings, "cell": s["cell"], "anchor": s["anchor"], "png": s["png"]}
        if write:
            mpath = os.path.join(MASK_DIR, s["png"])
            os.makedirs(os.path.dirname(mpath), exist_ok=True)
            mask.save(mpath)
        if s["kind"] in ("legs", "up"):
            layer_file["strips"][s["key"]] = {"cell": s["cell"], "anchor": s["anchor"], "mask": "masks/" + s["png"], "drawings": drawings}
        else:
            cf = clip_files.setdefault(s["clip"], {"about": "Run 09 B1 (tools/paperdoll/sockets_masks.py): sockets per drawing, cell px, facing right; foot_l = rear boot, foot_r = front boot",
                                                   "clip": s["clip"], "cell_size": s["cell"], "strips": {}})
            cf["strips"][s["key"]] = {"dir": s["dir"], "mask": "masks/" + s["png"], "drawings": drawings}
    if write:
        os.makedirs(SOCK_OUT, exist_ok=True)
        for clip, cf in clip_files.items():
            with open(os.path.join(SOCK_OUT, "%s_sockets.json" % clip), "w", encoding="utf-8") as f:
                json.dump(cf, f, indent=1)
        with open(os.path.join(SOCK_OUT, "layers_sockets.json"), "w", encoding="utf-8") as f:
            json.dump(layer_file, f, indent=1)
        regions = {"about": "Run 09 B1: the region colours of assets/approved/hero_pl/masks/*.png", "regions": REGION_HEX}
        with open(os.path.join(SOCK_OUT, "regions.json"), "w", encoding="utf-8") as f:
            json.dump(regions, f, indent=1)
    return report


# ---------------------------------------------------------------- the lead's sheets
SOCK_COL = {"hand": (255, 255, 255, 255), "hand_back": (0, 220, 255, 255), "back": (255, 40, 200, 255), "head": (255, 230, 0, 255),
            "foot_l": (40, 255, 60, 255), "foot_r": (255, 120, 0, 255)}
BG = (96, 112, 96, 255)


def sheet_sockets(report: dict, keys: list[str], path: str, scale: int = 3) -> None:
    rows = []
    for k in keys:
        info = report["by_key"][k]
        im = Image.open(os.path.join(STRIP_DIR, info["png"])).convert("RGBA")
        bg = Image.new("RGBA", im.size, BG)
        bg.alpha_composite(im)
        for d in info["drawings"]:
            for s in SOCKETS:
                if s in d:
                    bg.putpixel((d["i"] * int(info["cell"][0]) + d[s][0], d[s][1]), SOCK_COL[s])
        rows.append((k, bg.resize((bg.size[0] * scale, bg.size[1] * scale), Image.NEAREST)))
    W = max(r[1].size[0] for r in rows) + 8
    H = sum(r[1].size[1] + 14 for r in rows) + 40
    out = Image.new("RGBA", (W, H), (30, 30, 36, 255))
    dr = ImageDraw.Draw(out)
    y = 4
    legend = "  ".join(s for s in SOCKETS)
    dr.text((4, y), "sockets as 1 px dots (3x): hand white, hand_back cyan, back magenta, head yellow, foot_l green, foot_r orange", fill=(230, 230, 230, 255))
    y += 20
    for k, im in rows:
        dr.text((4, y), k, fill=(230, 230, 230, 255))
        y += 12
        out.paste(im, (4, y))
        y += im.size[1] + 2
    os.makedirs(os.path.dirname(path), exist_ok=True)
    out.save(path)


def dye_cell(cell: Image.Image, regcell: Image.Image, region: str, ramp: list[str]) -> Image.Image:
    """The game's dye, in Python: the region's source colours sorted by brightness map onto the ramp (dark -> light)."""
    out = cell.copy()
    op, mp = out.load(), regcell.load()
    want = rgb(REGION_HEX[region])
    src = sorted({out.getpixel((x, y))[:3] for y in range(out.size[1]) for x in range(out.size[0]) if mp[x, y] == want},
                 key=lambda c: 0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2])
    k = len(src)
    lut = {c: rgb(ramp[int(round(i * (len(ramp) - 1) / max(1, k - 1)))]) for i, c in enumerate(src)}
    for y in range(out.size[1]):
        for x in range(out.size[0]):
            if mp[x, y] == want:
                op[x, y] = lut[op[x, y][:3]]
    return out


def sheet_boots_red(report: dict, path: str, n: int = 20, scale: int = 3, seed: int = 9) -> list[str]:
    pal = load_json(os.path.join(ROOT, "art", "palette.json"))
    ramp = pal["ramps"]["ferrum"]
    pool = [(k, d["i"]) for k, info in report["by_key"].items() for d in info["drawings"] if d.get("feet_show")]
    random.Random(seed).shuffle(pool)
    pick = pool[:n]
    tiles = []
    for k, i in pick:
        info = report["by_key"][k]
        cw, ch = int(info["cell"][0]), int(info["cell"][1])
        im = Image.open(os.path.join(STRIP_DIR, info["png"])).convert("RGBA").crop((i * cw, 0, (i + 1) * cw, ch))
        mk = Image.open(os.path.join(MASK_DIR, info["png"])).convert("RGBA").crop((i * cw, 0, (i + 1) * cw, ch))
        dyed = dye_cell(im, mk, "boots", ramp)
        pair = Image.new("RGBA", (cw * 2 + 2, ch), BG)
        pair.alpha_composite(im, (0, 0))
        pair.alpha_composite(dyed, (cw + 2, 0))
        tiles.append(("%s#%d" % (k, i), pair.resize((pair.size[0] * scale, ch * scale), Image.NEAREST)))
    cols = 4
    tw = max(t[1].size[0] for t in tiles) + 8
    th = max(t[1].size[1] for t in tiles) + 16
    out = Image.new("RGBA", (tw * cols + 8, th * ((len(tiles) + cols - 1) // cols) + 24), (30, 30, 36, 255))
    dr = ImageDraw.Draw(out)
    dr.text((4, 4), "20 random drawings with feet: left as drawn, right with the boots region dyed with the ferrum ramp (red), 3x", fill=(230, 230, 230, 255))
    for j, (name, t) in enumerate(tiles):
        x, y = 4 + (j % cols) * tw, 24 + (j // cols) * th
        dr.text((x, y), name, fill=(230, 230, 230, 255))
        out.paste(t, (x, y + 12))
    out.save(path)
    return [t[0] for t in tiles]


def sheet_masks(report: dict, keys: list[str], path: str, scale: int = 3) -> None:
    rows = []
    for k in keys:
        info = report["by_key"][k]
        im = Image.open(os.path.join(MASK_DIR, info["png"])).convert("RGBA")
        bg = Image.new("RGBA", im.size, (30, 30, 36, 255))
        bg.alpha_composite(im)
        rows.append((k, bg.resize((im.size[0] * scale, im.size[1] * scale), Image.NEAREST)))
    W = max(r[1].size[0] for r in rows) + 8
    H = sum(r[1].size[1] + 14 for r in rows) + 24
    out = Image.new("RGBA", (W, H), (30, 30, 36, 255))
    dr = ImageDraw.Draw(out)
    dr.text((4, 4), "region masks: boots red, coat violet, trousers teal, skin peach, hair gold, leather brown, trim cyan, other dark", fill=(230, 230, 230, 255))
    y = 24
    for k, im in rows:
        dr.text((4, y), k, fill=(230, 230, 230, 255))
        y += 12
        out.paste(im, (4, y))
        y += im.size[1] + 2
    out.save(path)


SHEET_KEYS = ["idle", "run", "jump_rise", "jump_fall", "jump_land", "double_jump", "sword_hit1", "sword_hit2", "sword_hit3_run", "sword_air",
              "magic_cast_r", "dash"]


def main() -> int:
    report = build(write=True)
    print("strips %d, drawings %d" % (report["strips"], report["drawings"]))
    print("boots found on %d of %d drawings with feet (%.1f%%)" % (report["boots_found"], report["feet_drawings"],
                                                                  100.0 * report["boots_found"] / max(1, report["feet_drawings"])))
    print("no boots:", report["no_boots"][:30])
    print("sockets off the body:", len(report["sockets_off_body"]), report["sockets_off_body"][:20])
    if "--sheets" in sys.argv:
        os.makedirs(PROOF_DIR, exist_ok=True)
        keys = [k for k in SHEET_KEYS if k in report["by_key"]]
        sheet_sockets(report, keys, os.path.join(PROOF_DIR, "sockets_12_clips.png"))
        picked = sheet_boots_red(report, os.path.join(PROOF_DIR, "boots_red_20.png"))
        sheet_masks(report, keys + ["layers/run_legs", "layers/run_up"], os.path.join(PROOF_DIR, "masks_12_clips.png"))
        print("sheets in", PROOF_DIR, "boots sheet:", picked)
    return 0


if __name__ == "__main__":
    sys.exit(main())
