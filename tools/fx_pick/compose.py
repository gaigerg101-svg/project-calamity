"""Run 08 A1 step 2: composite every rendered candidate over a real game background with the hero, measure, write
the page data.

  python tools/fx_pick/compose.py [--only 01,02]

Reads proofs/fx_pick/sheets/<NN>_<L>/ (from render.py). Writes, under proofs/fx_pick/:
  cells/<NN>_<L>.png        composited frames at game scale 1x as one strip (the page steps it on a canvas)
  cells/<NN>_<L>_peak.png   the peak frame (most effect pixels), 1x
  rows/<NN>.png             cells A, B, C side by side at 3x (nearest), labelled: what the lead judges from
  candidates.json, data.js  per row and cell: effect id, palette, scale, sheet, frame size, frame count, measures

Background: proofs/n2/b1/bright_room.png (a 2x in-game capture of the lab, halved with nearest = 1x game pixels),
crop x 150..342, y 232..344 (192x112 game px; floor top at cell y 96).
Hero: assets/approved/hero_pl/<clip>.png drawing <n> (body only; the sword layer is not drawn), feet on the floor.
Coverage: hero pixels under effect pixels / hero pixels, for the effect drawn in front, worst frame. Over 50% the
effect is drawn behind the hero (rule 2) and the label says so. Screen wipes (transitions/*) stay in front: they are
UI-layer wipes that cover the whole screen by design; their % is printed and flagged.
"""
from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, str(Path(__file__).resolve().parent))
from rows import CURRENT, FORCE_BOX, LETTERS, ROWS, TARGET_ROWS  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
PICK = ROOT / "proofs" / "fx_pick"
SHEETS = PICK / "sheets"
CELLS = PICK / "cells"
ROWDIR = PICK / "rows"
HERO = ROOT / "assets" / "approved" / "hero_pl"
ANIM = ROOT / "data" / "anim" / "hero_pl"
BG_SRC = ROOT / "proofs" / "n2" / "b1" / "bright_room.png"
CW, CH = 192, 112
HX, HY = 64, 95  # hero feet (last body row) in the cell
MAX_FRAMES = 48
SCALE = 3
ANCHORS = {"feet": (0, 0), "front": (28, -24), "hand": (16, -30), "body": (0, -24), "head": (0, -52),
           "ground_front": (44, 0), "behind": (-22, -20), "ahead": (60, -24), "heels": (-8, 0),
           "contact": (44, -26)}
TARGET_X = 50  # hit rows: the plain target stands this far in front of the hero's feet
VEIL = 0.2  # one colour covering more than this share of the cell in a frame = a full-screen dither veil: dropped
# effects the game uses through a calamity/* copy (same art): counted as used, not new
DERIVED_USED = {"impacts/crit-hit", "impacts/parry", "impacts/hit-spark", "arcane/time-stop", "weather/god-rays",
                "melee/sword-slash", "melee/dagger-flurry", "arcane/blink-in", "arcane/blink-out"}


HERO_ONLY: list = [None]


def used_effects() -> set[str]:
    used = set(DERIVED_USED)
    for f in list((ROOT / "data").glob("*fx*.json")):
        used |= set(re.findall(r'"([a-z\-]+/[a-z0-9_\-]+)"', f.read_text(encoding="utf-8")))
    return used


def master_set() -> set[tuple[int, int, int]]:
    pal = json.loads((ROOT / "art" / "palette.json").read_text(encoding="utf-8"))
    out = set()
    for c in pal["master"]:
        h = c["hex"].lstrip("#")
        out.add((int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16)))
    return out


def background() -> Image.Image:
    im = Image.open(BG_SRC).convert("RGBA")
    im = im.resize((im.width // 2, im.height // 2), Image.NEAREST)
    return im.crop((150, 232, 150 + CW, 232 + CH))


def hero_layer(clip: str, drawing: int) -> Image.Image:
    info = json.loads((ANIM / f"{clip}.json").read_text(encoding="utf-8"))
    cw, ch = info["cell"]
    ax, ay = info["anchor"]
    strip = Image.open(HERO / f"{clip}.png").convert("RGBA")
    fr = strip.crop((drawing * cw, 0, drawing * cw + cw, ch))
    layer = Image.new("RGBA", (CW, CH), (0, 0, 0, 0))
    layer.paste(fr, (HX - ax, HY - ay), fr)
    return layer


def target_layer() -> Image.Image:
    """A plain training target (post, round body, head) in master palette leather colours, feet on the floor."""
    lay = Image.new("RGBA", (CW, CH), (0, 0, 0, 0))
    d = ImageDraw.Draw(lay)
    ink, dark, mid, tan = (11, 9, 18, 255), (59, 34, 31, 255), (107, 66, 48, 255), (156, 106, 66, 255)
    cx, fy = HX + TARGET_X, HY
    d.rectangle((cx - 1, fy - 18, cx + 1, fy), fill=dark, outline=ink)
    d.rectangle((cx - 6, fy, cx + 6, fy), fill=ink)
    d.ellipse((cx - 8, fy - 38, cx + 8, fy - 16), fill=mid, outline=ink)
    d.ellipse((cx - 4, fy - 34, cx + 1, fy - 26), fill=tan)
    d.ellipse((cx - 5, fy - 49, cx + 5, fy - 39), fill=mid, outline=ink)
    return lay


def effect_frames(rid: str, letter: str) -> tuple[list[Image.Image], dict]:
    d = SHEETS / f"{rid}_{letter}"
    m = json.loads((d / "meta.json").read_text(encoding="utf-8"))
    if m["effect"] == "nothing":
        return [], m
    js = json.loads((d / "fx.json").read_text(encoding="utf-8"))
    px = js["meta"]["pixelfx"]
    fw, fh = px["frameSize"]
    sheet = Image.open(d / "fx.png").convert("RGBA")
    n = min(px["frames"], MAX_FRAMES)
    frames = [sheet.crop((i * fw, 0, i * fw + fw, fh)) for i in range(n)]
    m["veil_removed"] = []
    if not m["effect"].startswith("transitions/"):
        for fr in frames:
            a = np.asarray(fr)
            cols, counts = np.unique(a[a[..., 3] > 0][:, :3], axis=0, return_counts=True)
            for c, k in zip(cols, counts):
                if k > VEIL * CW * CH and tuple(int(v) for v in c) not in m["veil_removed"]:
                    m["veil_removed"].append(tuple(int(v) for v in c))
        if m["veil_removed"]:
            out = []
            for fr in frames:
                a = np.asarray(fr).copy()
                for c in m["veil_removed"]:
                    a[(a[..., 0] == c[0]) & (a[..., 1] == c[1]) & (a[..., 2] == c[2])] = 0
                out.append(Image.fromarray(a, "RGBA"))
            frames = out
    m["frame_size"] = [fw, fh]
    m["pivot"] = px["pivot"]
    m["frames_total"] = px["frames"]
    m["frames_shown"] = n
    # zero-mixel check on the game-scale art (rule 7)
    a = np.asarray(sheet)
    alpha_ok = bool(np.isin(a[..., 3], [0, 255]).all())
    cols = {tuple(int(v) for v in c) for c in a[a[..., 3] > 0][:, :3]}
    m["alpha_ok"] = alpha_ok
    m["off_palette"] = len(cols - master_set())
    return frames, m


def place(rid: str, rid_anchor: str, m: dict, frames: list[Image.Image]) -> tuple[int, int, str]:
    """Top-left of the effect frame in the cell, and the anchor actually used.

    actor effects: their origin is the actor's feet, so the pivot goes on the hero's feet (or the target's feet in
    the hit rows). Screen effects (transitions, weather, anchor 'center'): centred on the cell. Everything else:
    the union box of all frames is centred on the anchor point (ground anchors: box bottom on the floor)."""
    fw, fh = m["frame_size"]
    px, py = m["pivot"]
    if m.get("actor") and rid not in FORCE_BOX and rid not in TARGET_ROWS:
        return HX - px, HY + 1 - py, "actor at hero feet"
    if rid_anchor == "center" or m["effect"].startswith("transitions/") or m["effect"].startswith("weather/"):
        return (CW - fw) // 2, (CH - fh) // 2, "screen centre"
    union = np.zeros((fh, fw), bool)
    for fr in frames:
        union |= np.asarray(fr)[..., 3] > 0
    ys, xs = np.nonzero(union)
    bx0, bx1, by0, by1 = int(xs.min()), int(xs.max()), int(ys.min()), int(ys.max())
    if rid in TARGET_ROWS:
        rid_anchor = "contact"
    dx, dy = ANCHORS[rid_anchor]
    ax, ay = HX + dx, HY + dy
    x = ax - (bx0 + bx1) // 2
    if rid_anchor in ("feet", "ground_front", "heels"):
        y = HY - by1  # box bottom on the floor line (hero's last body row)
    else:
        y = ay - (by0 + by1) // 2
    return x, y, rid_anchor + " (box centred)"


def build_cell(rid: str, letter: str, anchor: str, bg: Image.Image, hero: Image.Image, used: set[str]) -> dict:
    frames, m = effect_frames(rid, letter)
    hero_mask = np.asarray(HERO_ONLY[0])[..., 3] > 0
    hero_px = int(hero_mask.sum())
    out_frames: list[Image.Image] = []
    rec: dict = {"letter": letter, "effect": m["effect"]}
    if not frames:
        f = bg.copy()
        f.alpha_composite(hero)
        out_frames = [f]
        rec.update({"layer": "-", "cover_worst": 0, "frames": 1, "fps": 1, "peak": 0, "size": [0, 0], "unused": False,
                    "anchor": "-", "palette": [], "scale": 1, "sheet": None, "frame_size": [0, 0], "alpha_ok": True,
                    "off_palette": 0, "note": "nothing: no effect at all"})
    else:
        x, y, used_anchor = place(rid, anchor, m, frames)
        layers = []
        covers = []
        counts = []
        for fr in frames:
            lay = Image.new("RGBA", (CW, CH), (0, 0, 0, 0))
            lay.paste(fr, (x, y), fr)
            mask = np.asarray(lay)[..., 3] > 0
            covers.append(float((mask & hero_mask).sum()) / max(1, hero_px))
            counts.append(int(mask.sum()))
            layers.append(lay)
        worst = max(covers)
        is_wipe = m["effect"].startswith("transitions/")
        layer = "front" if (worst <= 0.5 or is_wipe) else "behind"
        union = np.zeros((CH, CW), bool)
        for lay in layers:
            union |= np.asarray(lay)[..., 3] > 0
        ys, xs = np.nonzero(union)
        size = [int(xs.max() - xs.min() + 1), int(ys.max() - ys.min() + 1)] if len(xs) else [0, 0]
        for lay in layers:
            f = bg.copy()
            if layer == "behind":
                f.alpha_composite(lay)
                f.alpha_composite(hero)
            else:
                f.alpha_composite(hero)
                f.alpha_composite(lay)
            out_frames.append(f)
        peak = int(np.argmax(counts))
        note = ""
        if layer == "behind":
            note = f"drawn behind: in front it would cover {round(worst * 100)}% of the hero"
        elif is_wipe and worst > 0.5:
            note = f"screen wipe (UI layer): covers {round(worst * 100)}% of the hero by design"
        rec.update({"layer": layer, "cover_worst": round(worst * 100), "frames": len(frames), "fps": m["fps"],
                    "peak": peak, "size": size, "unused": m["effect"].partition("@")[0] not in used, "anchor": used_anchor,
                    "palette": m["palette"], "scale": 1, "sheet": f"sheets/{rid}_{letter}/fx.png",
                    "frame_size": m["frame_size"], "frames_total": m["frames_total"], "alpha_ok": m["alpha_ok"],
                    "off_palette": m["off_palette"], "name": m.get("name", ""), "desc": m.get("desc", ""), "note": note,
                    "veil_removed": len(m["veil_removed"])})
        if m["veil_removed"]:
            rec["note"] = (rec["note"] + "; " if rec["note"] else "") + "full-screen dither veil removed"
    strip = Image.new("RGBA", (CW * len(out_frames), CH))
    for i, f in enumerate(out_frames):
        strip.paste(f, (i * CW, 0))
    strip.save(CELLS / f"{rid}_{letter}.png", optimize=True)
    if rec["effect"].startswith("transitions/"):
        n = len(out_frames)
        picks = [0, n // 3, (2 * n) // 3, n - 1]
        grid = Image.new("RGBA", (CW * 2 + 2, CH * 2 + 2), (18, 16, 26, 255))
        for k, fi in enumerate(picks):
            grid.paste(out_frames[fi], ((k % 2) * (CW + 2), (k // 2) * (CH + 2)))
        grid.save(CELLS / f"{rid}_{letter}_peak.png")
        rec["still_kind"] = "wipe: start, 1/3, 2/3, end at 1x"
        rec["_grid"] = grid
    else:
        out_frames[rec["peak"]].save(CELLS / f"{rid}_{letter}_peak.png")
    rec["strip"] = f"cells/{rid}_{letter}.png"
    rec["still"] = f"cells/{rid}_{letter}_peak.png"
    rec["_peak_img"] = out_frames[rec["peak"]]
    return rec


def keep_cell(rid: str, anchor: str, bg: Image.Image, hero: Image.Image) -> dict:
    """The KEEP choice: a still of what the game shows for this event today (its approved sheet), or nothing."""
    key = CURRENT.get(rid)
    if not key:
        return {"current": None, "still": None}
    entry = None
    for f in (ROOT / "data").glob("fx_catalog*.json"):
        cat = json.loads(f.read_text(encoding="utf-8"))
        if key in cat:
            entry = cat[key]
            break
    if not entry or "sheet" not in entry:
        return {"current": key, "still": None}
    sheet_path = ROOT / entry["sheet"].replace("res://", "")
    if not sheet_path.exists():
        return {"current": key, "still": None, "pixelfx_id": entry.get("pixelfx_id")}
    sheet = Image.open(sheet_path).convert("RGBA")
    fw, fh = entry["size"]
    row = 0
    if entry.get("row_order"):
        ro = entry["row_order"]
        row = min(range(len(ro)), key=lambda i: abs(ro[i]))
    n = max(1, min(int(entry.get("frames", sheet.width // fw)), sheet.width // fw))
    frames = [sheet.crop((i * fw, row * fh, i * fw + fw, row * fh + fh)) for i in range(n)]
    m = {"effect": entry.get("pixelfx_id", key), "frame_size": [fw, fh], "pivot": entry.get("pivot", [fw // 2, fh // 2]), "actor": False}
    x, y, _ = place(rid, anchor if anchor != "center" else "body", m, frames)
    counts = [int((np.asarray(fr)[..., 3] > 0).sum()) for fr in frames]
    fr = frames[int(np.argmax(counts))]
    lay = Image.new("RGBA", (CW, CH), (0, 0, 0, 0))
    lay.paste(fr, (x, y), fr)
    hm = np.asarray(HERO_ONLY[0])[..., 3] > 0
    cover = float(((np.asarray(lay)[..., 3] > 0) & hm).sum()) / max(1, int(hm.sum()))
    f = bg.copy()
    if cover > 0.5:
        f.alpha_composite(lay)
        f.alpha_composite(hero)
    else:
        f.alpha_composite(hero)
        f.alpha_composite(lay)
    f.save(CELLS / f"{rid}_K_peak.png")
    return {"current": key, "pixelfx_id": entry.get("pixelfx_id"), "still": f"cells/{rid}_K_peak.png", "cover": round(cover * 100)}


def font(size: int) -> ImageFont.FreeTypeFont | ImageFont.ImageFont:
    for name in ("arialbd.ttf", "arial.ttf", "DejaVuSans.ttf"):
        try:
            return ImageFont.truetype(name, size)
        except OSError:
            continue
    return ImageFont.load_default()


def row_png(rid: str, event: str, ramp: str, cells: list[dict]) -> None:
    gap, head, sub = 12, 40, 54
    w = 3 * CW * SCALE + 4 * gap
    h = head + sub + CH * SCALE + gap
    im = Image.new("RGB", (w, h), (18, 16, 26))
    d = ImageDraw.Draw(im)
    d.text((gap, 8), f"{rid}  {event}   (owner ramp: {ramp})", fill=(255, 230, 140), font=font(24))
    for i, c in enumerate(cells):
        x = gap + i * (CW * SCALE + gap)
        y = head
        d.text((x, y), f"{rid}{c['letter']}  {c['effect']}", fill=(255, 255, 255), font=font(20))
        if c["effect"] == "nothing":
            line = "no effect (GG: soft landings throw no dust)"
        else:
            wipe = " (screen wipe)" if c["effect"].startswith("transitions/") else ""
            line = (f"{c['layer']}{wipe}  worst cover {c['cover_worst']}%  size {c['size'][0]}x{c['size'][1]}  "
                    f"peak f{c['peak'] + 1}/{c['frames']}  {'NEW' if c['unused'] else 'in game'}")
        d.text((x, y + 26), line, fill=(200, 200, 220), font=font(15))
        if c.get("_grid") is not None:
            g = c["_grid"].convert("RGB")
            im.paste(g, (x + (CW * SCALE - g.width) // 2, head + sub + (CH * SCALE - g.height) // 2))
            d.text((x + 4, head + sub + 2), "wipe at 1x: start | 1/3 / 2/3 | end", fill=(255, 230, 140), font=font(14))
        else:
            big = c["_peak_img"].convert("RGB").resize((CW * SCALE, CH * SCALE), Image.NEAREST)
            im.paste(big, (x, head + sub))
    im.save(ROWDIR / f"{rid}.png", optimize=True)


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", default="")
    a = ap.parse_args()
    only = set(a.only.split(",")) if a.only else None
    CELLS.mkdir(parents=True, exist_ok=True)
    ROWDIR.mkdir(parents=True, exist_ok=True)
    bg = background()
    used = used_effects()
    cand_path = PICK / "candidates.json"
    old = {r["id"]: r for r in json.loads(cand_path.read_text(encoding="utf-8"))} if cand_path.exists() else {}
    rows_out = []
    for rid, event, ramp, anchor, clip, drawing, cands in ROWS:
        if only and rid not in only and rid in old:
            rows_out.append(old[rid])
            continue
        hero = hero_layer(clip, drawing)
        HERO_ONLY[0] = hero
        if rid in TARGET_ROWS:
            tgt = target_layer()
            tgt.alpha_composite(hero)
            hero = tgt
        cells = []
        for letter, _eff in zip(LETTERS, cands):
            try:
                cells.append(build_cell(rid, letter, anchor, bg, hero, used))
            except FileNotFoundError as e:
                print(f"{rid}{letter} missing render: {e}")
                return 1
        row_png(rid, event, ramp, cells)
        for c in cells:
            c.pop("_peak_img", None)
            c.pop("_grid", None)
        keep = keep_cell(rid, anchor, bg, hero)
        rows_out.append({"id": rid, "event": event, "ramp": ramp, "hero": f"{clip} drawing {drawing}", "cells": cells, "keep": keep})
        print(rid, event, " | ".join(f"{c['letter']} {c['effect']} {c.get('layer')} {c.get('cover_worst')}% {c.get('size')}" for c in cells))
    cand_path.write_text(json.dumps(rows_out, indent=1), encoding="utf-8")
    (PICK / "data.js").write_text("window.FX_ROWS = " + json.dumps(rows_out) + ";\n", encoding="utf-8")
    effects = [c["effect"] for r in rows_out for c in r["cells"] if c["effect"] != "nothing"]
    dup = {e for e in effects if effects.count(e) > 1}
    new = {c["effect"] for r in rows_out for c in r["cells"] if c.get("unused")}
    bad = [f"{r['id']}{c['letter']}" for r in rows_out for c in r["cells"] if not c.get("alpha_ok", True) or c.get("off_palette", 0)]
    print(f"rows {len(rows_out)}  effects {len(effects)}  not used in game {len(new)}  duplicates {sorted(dup) or 'none'}  zero-mixel fails {bad or 'none'}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
