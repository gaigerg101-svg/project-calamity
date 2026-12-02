"""Run 55 lane A: the Forest's hanging husk and lantern bloom (ranking 5-6: their strikes were 2-drawing loops) on method (ii): a rig on each one's ONE
approved drawing (assets/enemies/forest/<k>/<k>.png idle 0), the burst / death ONE drawn pose each (from style, batches 80-83) moved rigidly.
OFF on the showcase route: R55Scope.enemy_anim() is false on the BEGIN route until F2 R55 BEGIN PARTS. The sheet goes beside BOTH bases the enemy may read
(assets/enemies/forest/<k>/ and, when F2 R52 FOREST ENEMIES is on, assets/enemies_r52/forest/<k>/): the r55 sheet carries its own cell and anchor.
  husk  drop 36 / 120 / 60: the sac sways wider and wider on its root (the other way first), a freeze; the root snaps and it falls, the stub flapping
        (a 4-drawing loop); it lands burst open and quivers there (the punish window)
  bloom seed 32 / 4 / 54: the stalk bends back away from him (the other way first), a freeze; it whips forward and spits; the stalk's sway dies away
python tools/r55a/forest55.py [--write]
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
for d in ("tools/r45m", "tools/r52e"):
    sys.path.insert(0, str(ROOT / d))
sys.path.insert(0, str(HERE))
import clipkit as ck  # noqa: E402
import bake55  # noqa: E402
import trooper55 as t  # noqa: E402

B = ROOT / "proofs/r55/a/batches"
PROOF = ROOT / "proofs/r55/a/forest"
CELL = (64, 64)
ANCHOR = (32, 61)


def src(kind: str) -> Path:
    p = HERE / "src" / f"forest_{kind}_idle.png"
    if not p.exists():
        Image.open(ROOT / f"assets/enemies/forest/{kind}/{kind}.png").convert("RGBA").crop((0, 0, 64, 64)).save(p)
    return p


HUSK_PARTS = [
    {"name": "rope_top", "poly": [[26, 0], [40, 0], [40, 17.5], [26, 17.5]], "colours": "any", "pivot": [31, 1], "parent": None, "z": 0},
    {"name": "rope_low", "poly": [[26, 17.5], [40, 17.5], [40, 33.5], [26, 33.5]], "colours": "any", "pivot": [33, 17.5], "parent": "rope_top", "z": 0},
    {"name": "sac", "poly": None, "pivot": [33, 33.5], "parent": "rope_low", "z": 1},
]
BLOOM_PARTS = [
    {"name": "bulb", "poly": [[10, 2], [50, 2], [50, 29.5], [10, 29.5]], "colours": "any", "pivot": [31, 29], "parent": "stalk", "z": 2},
    {"name": "stalk", "poly": [[10, 29.5], [50, 29.5], [50, 45.5], [10, 45.5]], "colours": "any", "pivot": [28, 45], "parent": None, "z": 1},
    {"name": "base", "poly": None, "pivot": [30, 52], "parent": None, "z": 0},
]


def hp(top=0.0, low=0.0, sac=0.0, dy=0.0, snapped=False) -> dict:
    g = {"rope_top": {"rot": top, "dy": dy}, "rope_low": {"rot": low}, "sac": {"rot": sac}}
    return g


# the fall: the root above the snap stays on the ceiling: a parts list whose rope_top keeps no pixels (dropped), the stub and the sac fall
HUSK_FALL_PARTS = [dict(p, drop=["rope_top"]) if p["name"] == "rope_top" else p for p in HUSK_PARTS]


HUSK_TELL = [hp(-2, 1, 1), hp(3, -1, -1), hp(-5, 2, 2), hp(6, -2, -2), hp(-8, 3, 3), hp(9, -3, -3, -1), hp(-9, 3, 3, -1)]
HUSK_TELL_H = [3, 5, 5, 5, 5, 7, 6]  # 36 (the last two loop when a tell runs long)
HUSK_FALL = [hp(0, 20, 4, snapped=True), hp(0, -14, -3, snapped=True), hp(0, 26, 5, snapped=True), hp(0, -18, -4, snapped=True)]
HUSK_FALL_H = [4, 4, 4, 4]  # looped over the fall (active 120)


def bp(stalk=0.0, bulb=0.0, dx=0.0) -> dict:
    return {"stalk": {"rot": stalk, "dx": dx}, "bulb": {"rot": bulb}}


BLOOM_TELL = [bp(4, 2), bp(-3, -2), bp(-8, -5), bp(-12, -8), bp(-15, -10), bp(-16, -11)]
BLOOM_TELL_H = [3, 5, 5, 5, 11, 3]  # 32
BLOOM_ATK = [bp(10, 8), bp(16, 12)]
BLOOM_ATK_H = [2, 2]  # 4
BLOOM_REC = [bp(14, 10), bp(-8, -6), bp(6, 4), bp(-4, -3), bp(3, 2), bp(-1, -1), bp(0, 0)]
BLOOM_REC_H = [8, 8, 8, 8, 8, 7, 7]  # 54


def bake(kind: str, parts: list[dict], frames: list[dict], tag: str) -> list[Image.Image]:
    rig = {"source": str(src(kind).relative_to(ROOT)).replace("\\", "/"), "keep_source_colours": True, "parts": parts, "frames": frames}
    return [im for im, _, _ in bake55.bake(rig, PROOF / "work" / tag)]


def place(png: Path, ref_png: Path, cx: float = 33, ground: int = 60, dx: int = 0, dy: int = 0) -> Image.Image:
    a = np.array(Image.open(png).convert("RGBA"))
    ref = np.array(Image.open(ref_png).convert("RGBA"))
    a = t.own_colours(a, ref)
    ys, xs = np.where(a[..., 3] > 0)
    piece = a[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    out = np.zeros((CELL[1], CELL[0], 4), dtype=np.uint8)
    x0 = int(round(cx - piece.shape[1] / 2)) + dx
    y0 = ground - piece.shape[0] + 1 + dy
    sx0, sy0 = max(0, -x0), max(0, -y0)
    x0c, y0c = max(0, x0), max(0, y0)
    h = min(piece.shape[0] - sy0, CELL[1] - y0c)
    w = min(piece.shape[1] - sx0, CELL[0] - x0c)
    out[y0c:y0c + h, x0c:x0c + w] = piece[sy0:sy0 + h, sx0:sx0 + w]
    return Image.fromarray(out)


PICKS = {"husk_burst": ("80_husk_burst_style", 4), "husk_death": ("81_husk_death_style", 6), "bloom_death": ("83_bloom_death_style", 7)}


def pick(name: str) -> Path:
    bdir, c = PICKS[name]
    return B / bdir / f"cand_{c:02d}.png"


def husk() -> tuple[dict, dict]:
    s = src("hanging_husk")
    ck.use_source_colours(s)
    out = {"drop_tell_r55": bake("hanging_husk", HUSK_PARTS, HUSK_TELL, "ht"), "drop_attack_r55": bake("hanging_husk", HUSK_FALL_PARTS, HUSK_FALL, "hf")}
    burst = pick("husk_burst")
    out["drop_recover_r55"] = [place(burst, s, dy=1), place(burst, s), place(burst, s, dx=1), place(burst, s), place(burst, s, dx=-1), place(burst, s),
                               place(burst, s, dx=1), place(burst, s), place(burst, s, dx=-1), place(burst, s)]
    out["death_r55"] = [place(burst, s), place(pick("husk_death"), s)]
    meta = {"drop_tell_r55": {"holds": HUSK_TELL_H, "fps": 10, "loop": False, "raw": True, "loop_from": 5},
            "drop_attack_r55": {"holds": HUSK_FALL_H, "fps": 15, "loop": True, "raw": True, "loop_from": 0},
            "drop_recover_r55": {"holds": [3, 6, 6, 6, 6, 6, 6, 6, 6, 9], "fps": 10, "loop": False, "raw": True},
            "death_r55": {"holds": [6, 12], "fps": 6, "loop": False, "raw": True}}
    return out, meta


def bloom() -> tuple[dict, dict]:
    s = src("lantern_bloom")
    ck.use_source_colours(s)
    out = {"seed_tell_r55": bake("lantern_bloom", BLOOM_PARTS, BLOOM_TELL, "bt"), "seed_attack_r55": bake("lantern_bloom", BLOOM_PARTS, BLOOM_ATK, "ba"),
           "seed_recover_r55": bake("lantern_bloom", BLOOM_PARTS, BLOOM_REC, "br")}
    out["death_r55"] = bake("lantern_bloom", BLOOM_PARTS, [bp(10, 14), bp(20, 26)], "bd") + [place(pick("bloom_death"), s, cx=31)]
    meta = {"seed_tell_r55": {"holds": BLOOM_TELL_H, "fps": 10, "loop": False, "raw": True, "loop_from": 4},
            "seed_attack_r55": {"holds": BLOOM_ATK_H, "fps": 30, "loop": False, "raw": True},
            "seed_recover_r55": {"holds": BLOOM_REC_H, "fps": 10, "loop": False, "raw": True},
            "death_r55": {"holds": [5, 6, 12], "fps": 8, "loop": False, "raw": True}}
    return out, meta


def write(kind: str, out: dict, meta: dict) -> None:
    from trim import trim_sheet
    for k, v in meta.items():
        assert len(v["holds"]) == len(out[k]), k
    ck.contact_sheet(out, PROOF / f"{kind}_r55_3x.png", None, scale=3, holds={k: v["holds"] for k, v in meta.items()})
    if "--write" not in sys.argv:
        return
    xclips, xcell, xanchor = trim_sheet(out, ANCHOR)
    for root in (ROOT / f"assets/enemies/forest/{kind}", ROOT / f"assets/enemies_r52/forest/{kind}"):
        entry = ck.write_extra_sheet(root / f"{kind}_r55.png", xclips, xcell, xanchor, meta)
        entry["_about"] = "Run 55 lane A: tools/r55a/forest55.py (method ii; OFF on the showcase route until R55 BEGIN PARTS); loaded only while R55Scope.enemy_anim()"
        (root / f"{kind}_r55.json").write_text(json.dumps(entry, indent=1) + t.NL, encoding="utf-8", newline=t.NL)
    print("wrote", kind, xcell, xanchor, {k: len(v) for k, v in out.items()})


if __name__ == "__main__":
    o, m = husk()
    write("hanging_husk", o, m)
    o, m = bloom()
    write("lantern_bloom", o, m)
