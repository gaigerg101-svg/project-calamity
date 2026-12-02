#!/usr/bin/env python3
"""Run 56 lane A: an idle for a story person on RIGID PARTS (ANSWERS 10, the pinned method: no redraw, no boil). One kept drawing is cut into
parts by row bands and column rules (legs / torso + arms + what the hands hold / head / hair), and each part moves by whole pixels per drawing:
the chest rises, the head rides up a beat later, the hair lags one more; nothing scales or rotates. The 1 px seam a moved part leaves is
filled with the part's own edge row (the part stretches by its edge, it never tears).

  python tools/r56a/idle56.py seren     ->  assets/npc/seren56/seren56.png + .json (seren28's sheet with its idle and stance rows replaced)
  python tools/r56a/idle56.py corvin    ->  assets/npc/corvin56/corvin56.png + .json (corvin28's sheet, idle / sit / breathe rows replaced)
Prints each new clip's holds; writes a 4x strip of the cycle beside the old one to proofs/r56/a/idles/<who>_cycle_4x.png.
"""
from __future__ import annotations

import json
import shutil
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]

# who -> source id, the rows to rebuild {clip: source drawing index}, and the part rules (absolute cell px):
#   head: rows y <= neck (x >= hair_x); hair: rows y <= neck, x < hair_x; torso: neck < y <= waist, plus `held` (x >= held_x and y > held_y);
#   legs: the rest. Offsets per drawing: (torso_dy, head_dy, hair_dx, hair_dy).
SPECS = {
    "seren": {"src": "seren28", "clips": {"idle": {"idx": 0, "neck": 38, "hair_x": 37, "waist": 58, "held_x": 49, "held_y": 53}}},
    # Corvin at home: seated (sit and breathe share row 0) and standing (idle, row 1); no hair part (hair_x 0: the head is one part)
    "corvin": {"src": "corvin28", "cycle": "nod", "clips": {"sit": {"idx": 0, "neck": 37, "hair_x": 0, "waist": 50, "held_x": 999, "held_y": 999, "also": ["breathe"]},
                                            "idle": {"idx": 0, "neck": 22, "hair_x": 0, "waist": 50, "held_x": 999, "held_y": 999}}},
    # the town's people (their idle was 2 drawings at 20 ticks: A A B B, the upper body 1 px): rows from their own toggle's changed band
    "villager1": {"src": "villager1", "cycle": "nod", "clips": {"idle": {"idx": 0, "neck": 30, "hair_x": 0, "waist": 48, "held_x": 999, "held_y": 999}}},
    "villager2": {"src": "villager2", "cycle": "nod", "clips": {"idle": {"idx": 0, "neck": 29, "hair_x": 0, "waist": 46, "held_x": 999, "held_y": 999}}},
    "villager3": {"src": "villager3", "cycle": "nod", "clips": {"idle": {"idx": 0, "neck": 28, "hair_x": 0, "waist": 47, "held_x": 999, "held_y": 999}}},
}
# a breath: the chest rises, the head rides up a beat later, the hair lags; then the chest settles first (follow-through)
## (the hair never moves sideways: a 1 px sideways shift tears a column through the hair mass where the hair and head parts meet; it lags vertically)
CYCLE = [((0, 0, 0, 0), 12), ((-1, 0, 0, 0), 10), ((-1, -1, 0, 0), 12), ((-1, -1, 0, 1), 10), ((0, -1, 0, 1), 12), ((0, 0, 0, -1), 10)]
## a person with no hair part (Corvin): the hair beats would repeat the drawing before them (22 ticks of one picture in game): the head
## settles 1 px down at the bottom of the breath instead (a slow nod)
CYCLE_NOD = [((0, 0, 0, 0), 12), ((-1, 0, 0, 0), 10), ((-1, -1, 0, 0), 12), ((0, -1, 0, 0), 10), ((0, 0, 0, 0), 12), ((0, 1, 0, 0), 10)]


def parts(cell: Image.Image, sp: dict) -> dict[str, Image.Image]:
    w, h = cell.size
    out = {k: Image.new("RGBA", (w, h), (0, 0, 0, 0)) for k in ("legs", "torso", "head", "hair")}
    px = cell.load()
    o = {k: v.load() for k, v in out.items()}
    for y in range(h):
        for x in range(w):
            p = px[x, y]
            if p[3] == 0:
                continue
            if y <= sp["neck"]:
                k = "head" if x >= sp["hair_x"] else "hair"
            elif y <= sp["waist"] or (x >= sp["held_x"] and y > sp["held_y"]):
                k = "torso"
            else:
                k = "legs"
            o[k][x, y] = p
    return out


def shifted(img: Image.Image, dx: int, dy: int, seam_row: int | None) -> Image.Image:
    """`img` moved by (dx, dy); when it moves UP, its bottom edge row (seam_row) is also kept in place: the 1 px gap fills with its own edge."""
    can = Image.new("RGBA", img.size, (0, 0, 0, 0))
    if seam_row is not None and dy < 0:
        edge = img.crop((0, seam_row, img.width, seam_row + 1))
        for k in range(-dy):
            can.alpha_composite(edge, (dx, seam_row - k))
    can.alpha_composite(img, (dx, dy))
    return can


def build(who: str) -> None:
    sp = SPECS[who]
    global CYCLE
    if sp.get("cycle") == "nod":
        CYCLE = CYCLE_NOD
    src = ROOT / "assets" / "npc" / sp["src"]
    meta = json.loads((src / f"{sp['src']}.json").read_text(encoding="utf-8"))
    sheet = Image.open(src / f"{sp['src']}.png").convert("RGBA")
    cw, ch = meta["cell"]
    new_id = f"{who}56"
    dst = ROOT / "assets" / "npc" / new_id
    dst.mkdir(parents=True, exist_ok=True)
    cols = max(sheet.width // cw, len(CYCLE))
    out = Image.new("RGBA", (cols * cw, sheet.height), (0, 0, 0, 0))
    out.alpha_composite(sheet, (0, 0))
    strips = []
    for clip, rule in sp["clips"].items():
        cd = meta["clips"][clip]
        row = cd["row"]
        idx = int(rule["idx"])
        base = sheet.crop((idx * cw, row * ch, (idx + 1) * cw, (row + 1) * ch))
        pt = parts(base, rule)
        out.paste(Image.new("RGBA", (cols * cw, ch), (0, 0, 0, 0)), (0, row * ch))
        cells = []
        for i, ((tdy, hdy, hrx, hry), _hold) in enumerate(CYCLE):
            c = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
            c.alpha_composite(pt["legs"])
            c.alpha_composite(shifted(pt["torso"], 0, tdy, rule["waist"]))
            c.alpha_composite(shifted(pt["hair"], hrx, tdy + hdy + hry, rule["neck"]))
            c.alpha_composite(shifted(pt["head"], 0, tdy + hdy, rule["neck"]))
            out.alpha_composite(c, (i * cw, row * ch))
            cells.append(c)
        for c2 in [clip] + list(rule.get("also", [])):
            meta["clips"][c2]["frames"] = len(CYCLE)
            meta["clips"][c2]["holds"] = [h for _o, h in CYCLE]
            meta["clips"][c2]["loop"] = True
        strips.append((clip, [sheet.crop((k * cw, row * ch, (k + 1) * cw, (row + 1) * ch)) for k in range(2)], cells))
        print(f"{new_id}:{clip} {len(CYCLE)} drawings, holds {cd['holds']} (was 2 drawings {meta['clips'][clip].get('holds')})")
    meta["_about"] = f"Run 56 lane A: {sp['src']} with its standing clips rebuilt on rigid parts (tools/r56a/idle56.py); every other clip as {sp['src']}"
    out.save(dst / f"{new_id}.png")
    (dst / f"{new_id}.json").write_text(json.dumps(meta, indent=1), encoding="utf-8", newline="\n")
    pdir = ROOT / "proofs" / "r56" / "a" / "idles"
    pdir.mkdir(parents=True, exist_ok=True)
    for clip, old, new in strips:
        s = Image.new("RGBA", (max(len(old), len(new)) * cw, ch * 2 + 2), (60, 64, 80, 255))
        for k, c in enumerate(old):
            s.alpha_composite(c, (k * cw, 0))
        for k, c in enumerate(new):
            s.alpha_composite(c, (k * cw, ch + 2))
        s.resize((s.width * 4, s.height * 4), Image.NEAREST).save(pdir / f"{who}_{clip}_cycle_4x.png")


if __name__ == "__main__":
    build(sys.argv[1])
