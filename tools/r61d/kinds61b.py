"""Run 61 D (N20; the lead's named slots 11:20): the Ram's charge, the Stump's bite and the Warden's wind-up with a part DRAWN IN CONTEXT by PixelLab
(docs/pixellab_log_r61_d.md: ram 683, stump 692, warden 702), placed on the kind's own drawings: each drawing's region is matched to the drawing the
part was drawn on (a shift of -4..4 px, the gallop's bob / the bite's lunge) and the drawn region is put there at that shift. Same drawings count and
holds as today (the ticks are the data's). Written as <kind>_r61.png/json beside the sheet: clips REPLACE the same names with WORLD > R61 SNOW ON.
  ram:    charge_strike_r54 (6 x 2 ticks, the gallop loop): the head bowed, the horns forward on every drawing (source: drawing 2)
  stump:  bite_strike (3, 4, 3): drawings 1-2 the open maw held (the gold throat = its parry; source: drawing 1)
  warden: beam_tell (13 drawings, 60 ticks): drawings 9-12 the top stones lifted apart with the crimson light between (source: drawing 12); its
          yellow / orange recoloured to the crimson ramp (gold is parry only; the Warden's beam is not parried)
python tools/r61d/kinds61b.py [--write] [--only=ram,stump,warden]"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "r45m"))
import clipkit as ck  # noqa: E402

GEN = ROOT / "proofs/r61/d/gen"
LOOK = ROOT / "proofs/r61/d/look"
ART = ROOT / "assets/enemies_r52/snow"
RED = (0xff, 0x3b, 0x2f)
HOT = (0xff, 0x5a, 0x5a)
CRIMSON = (0xe0, 0x31, 0x4a)
RED_DK = (0x7a, 0x3f, 0x48)
WHITE_HOT = (0xff, 0xd8, 0xd8)

KINDS = {
    "ram": {"json": "ram_r54.json", "clip": "charge_strike_r54", "src_i": 2, "cand": "r683.png", "pad": (0, 7), "region": (40, 7, 96, 49), "frames": [0, 1, 2, 3, 4, 5], "erase": (56, 0, 96, 30)},
    "stump": {"json": "stump.json", "clip": "bite_strike", "src_i": 1, "cand": "s692.png", "pad": (0, 0), "region": (54, 8, 108, 58), "frames": [1, 2]},
    "cub": {"json": "cub_r54.json", "clip": "pounce_strike_r54", "src_i": 4, "cand": "c712.png", "pad": (0, 6), "region": (52, 4, 100, 52), "frames": [2, 3, 4, 5, 6], "r": 8},
    "wisp": {"json": "wisp.json", "clip": "needle_strike", "src_i": 1, "cand": "w721.png", "pad": (0, 0), "region": (40, 14, 80, 52), "frames": [1]},
    "warden": {"json": "warden.json", "clip": "beam_tell", "src_i": 12, "cand": "w702.png", "pad": (0, 0), "region": (8, 0, 52, 36), "frames": [9, 10, 11, 12], "recolour": True, "static": True},
}


def sheet_of(kind: str, js: str) -> tuple[Image.Image, dict]:
    j = json.loads((ART / kind / js).read_text(encoding="utf-8"))
    e = j["extra"][0] if "extra" in j else j
    return Image.open(ART / kind / e["png"]).convert("RGBA"), e


def frames_of(im: Image.Image, e: dict, clip: str) -> list[Image.Image]:
    w, h = e["cell"]
    c = e["clips"][clip]
    return [im.crop((i * w, c["row"] * h, (i + 1) * w, (c["row"] + 1) * h)) for i in range(int(c["frames"]))]


def _on(f: Image.Image, w: int, h: int, px: int, py: int) -> Image.Image:
    c = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    c.alpha_composite(f, (px, py))
    return c


def best_shift(a: np.ndarray, b: np.ndarray, box: tuple[int, int, int, int], r: int = 4) -> tuple[int, int]:
    """The (dx, dy) that best lays drawing a's box onto drawing b (alpha + colour)."""
    x0, y0, x1, y1 = box
    best, arg = None, (0, 0)
    ra = a[y0:y1, x0:x1].astype(int)
    for dy in range(-r, r + 1):
        for dx in range(-r, r + 1):
            if y0 + dy < 0 or x0 + dx < 0 or y1 + dy > b.shape[0] or x1 + dx > b.shape[1]:
                continue
            rb = b[y0 + dy:y1 + dy, x0 + dx:x1 + dx].astype(int)
            score = np.abs(ra - rb).sum()
            if best is None or score < best:
                best, arg = score, (dx, dy)
    return arg


def recolour(a: np.ndarray, box: tuple[int, int, int, int]) -> None:
    x0, y0, x1, y1 = box
    for y in range(y0, y1):
        for x in range(x0, x1):
            r, g, b, al = a[y, x]
            if al == 0:
                continue
            if int(r) > 150 and int(g) > 110 and int(b) < 120:  # yellow / orange highlights -> the hot end of the crimson ramp
                a[y, x, :3] = WHITE_HOT if int(g) > 200 else HOT
            elif int(r) > 150 and int(g) > 60 and int(b) < 90:  # orange -> red
                a[y, x, :3] = RED
            elif int(r) > 100 and int(g) < 70 and int(b) < 60:  # deep orange-brown -> crimson
                a[y, x, :3] = CRIMSON


def build(kind: str) -> tuple[list[Image.Image], dict, dict]:
    k = KINDS[kind]
    im, e = sheet_of(kind, k["json"])
    ck.use_source_colours(ART / kind / e["png"])  # the kind's own colours stay exact (snap = the global palette + this sheet's colours; without it the ram came out lavender)
    frs = frames_of(im, e, k["clip"])
    cand = np.array(Image.open(GEN / k["cand"]).convert("RGBA"))
    px, py = k["pad"]
    h, w = cand.shape[:2]  # the drawings go onto the drawing canvas (wider: the drawn head / maw reaches past today's cell)
    frs = [_on(f, w, h, px, py) for f in frs]
    e = dict(e)
    e["cell"] = [w, h]
    e["anchor"] = [int(e["anchor"][0]) + px, int(e["anchor"][1]) + py]
    if k.get("recolour"):
        recolour(cand, k["region"])
    src = np.array(frs[k["src_i"]])
    x0, y0, x1, y1 = k["region"]
    out = [f.copy() for f in frs]
    for i in k["frames"]:
        a = np.array(frs[i])
        dx, dy = best_shift(src, a, k["region"], int(k.get("r", 4))) if i != k["src_i"] and not k.get("static") else (0, 0)
        b = a.copy()
        for y in range(y0, y1):
            for x in range(x0, x1):
                ty, tx = y + dy, x + dx
                if not (0 <= ty < h and 0 <= tx < w):
                    continue
                cs, ss = cand[y, x], src[y, x]
                changed = (int(cs[3]) >= 128) != (int(ss[3]) >= 128) or (int(cs[3]) >= 128 and int(np.abs(cs[:3].astype(int) - ss[:3].astype(int)).sum()) > 24)
                if changed:  # only the PART the drawing changed moves onto this drawing; its own body stays (no seam at the region's edge)
                    b[ty, tx] = cs if int(cs[3]) >= 128 else (0, 0, 0, 0)
        if "erase" in k:  # the drawing's old head moves with its own bob, not the body's: what is left of it above the new head goes
            ex0, ey0, ex1, ey1 = k["erase"]
            for y in range(ey0, ey1):
                for x in range(ex0, ex1):
                    sy, sx = y - dy, x - dx
                    inside = 0 <= sy < h and 0 <= sx < w and int(cand[sy, sx, 3]) >= 128
                    if not inside:
                        b[y, x] = (0, 0, 0, 0)
        out[i] = Image.fromarray(b)
        print(kind, "drawing", i, "shift", (dx, dy))
    return out, e, k


def main() -> None:
    write = "--write" in sys.argv
    only = next((a.split("=", 1)[1].split(",") for a in sys.argv if a.startswith("--only=")), list(KINDS))
    LOOK.mkdir(parents=True, exist_ok=True)
    for kind in only:
        frs, e, k = build(kind)
        cd = e["clips"][k["clip"]]
        holds = list(cd.get("holds", [4] * len(frs)))
        ck.contact_sheet({k["clip"]: frs, k["clip"] + "_today": [_on(f, frs[0].width, frs[0].height, k["pad"][0], k["pad"][1]) for f in frames_of(*sheet_of(kind, k["json"]), k["clip"])]}, LOOK / f"{kind}_r61_3x.png", None, holds={k["clip"]: holds, k["clip"] + "_today": holds})
        if write:
            meta = {k["clip"]: {"holds": holds, "fps": int(cd.get("fps", 10)), "loop": bool(cd.get("loop", False)), "raw": bool(cd.get("raw", True))}}
            if "loop_from" in cd:
                meta[k["clip"]]["loop_from"] = int(cd["loop_from"])
            entry = ck.write_extra_sheet(ART / kind / f"{kind}_r61.png", {k["clip"]: frs}, tuple(e["cell"]), tuple(e["anchor"]), meta)
            entry["_about"] = "Run 61 D: tools/r61d/kinds61b.py (a part drawn in context by PixelLab on the kind's own drawings); replaces this clip by name only with WORLD > R61 SNOW ON"
            (ART / kind / f"{kind}_r61.json").write_text(json.dumps(entry, indent=1) + "\n", encoding="utf-8", newline="\n")
            print("wrote", ART / kind / f"{kind}_r61.png")


if __name__ == "__main__":
    main()
