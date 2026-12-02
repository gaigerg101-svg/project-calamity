"""Run 52 lane E: the Ichor-touched Cub to Rimefang's standard: a NEW rig on tools/r45m/clipkit.py, cut from the ONE approved drawing (idle drawing 0 of the shipped sheet).
python tools/r52e/cub52.py [--write] [--sheet]
Parts: head, tail (children of the body), four legs (planted: the body lowers over them in a crouch), body. All moves are whole-pixel RotSprite bakes of the approved pixels (no redraw, no boil).
  base sheet  (96 x 64, anchor 48,57): idle 8 drawings x 4 ticks, walk = the shipped 4 drawings at 4 ticks (a fast trot: 96 px/s), the shipped tell / attack / hurt / death kept
  extra sheet (128 x 96, anchor 64,81): pounce_tell 6 drawings = 30 ticks (stalk, crouch, coil, a 12-tick freeze), pounce_strike 4 (a 2-tick launch with a smear, then three stretched poses),
    pounce_recover 9 = 42 (a 10-tick landing crouch, rising, a shake-out and a 3-drawing settle at 4 ticks), hurt 4, death 8
tell 30 / active 34 / recover 42, rect, knock = the shipped numbers (tests/r52_e_data_test.gd).
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / "tools" / "r45m"))
import clipkit as ck  # noqa: E402
sys.path.insert(0, str(Path(__file__).resolve().parent))
from trim import trim_sheet  # noqa: E402
sys.path.insert(0, str(HERE))
import bake52  # noqa: E402

SHIP = ROOT / "assets/enemies/snow/cub"
OUT = ROOT / "assets/enemies_r52/snow/cub"
WORK = ROOT / "proofs/r52/e/work/cub"
PROOF = ROOT / "proofs/r52/e/cub"
CELL_B = (96, 64)
ANCHOR_B = (48, 57)
CELL = (128, 96)
OFF = (16, 24)
ANCHOR = (64, 81)
ICE_HI = (0xf0, 0xf6, 0xff)
ICE = (0xc8, 0xd8, 0xff)


def sh(poly: list[list[float]]) -> list[list[float]]:
    return [[x + OFF[0], y + OFF[1]] for x, y in poly]


def pv(x: float, y: float) -> list[float]:
    return [x + OFF[0], y + OFF[1]]


def rig(src_rel: str, ground: int | None, frames: list[dict]) -> dict:
    r = {
        "source": src_rel,
        "keep_source_colours": True,
        "parts": [
            {"name": "head", "poly": sh([[54, 6], [84, 6], [84, 33], [68, 33], [60, 31], [54, 27]]), "colours": "any", "pivot": pv(58, 30), "parent": "body", "z": 3},
            {"name": "fore_f", "keep_top": 6, "poly": sh([[63.5, 36], [77, 36], [77, 60], [63.5, 60]]), "colours": "any", "pivot": pv(66, 38), "parent": None, "z": 0},
            {"name": "fore_n", "keep_top": 6, "poly": sh([[54, 36], [63.5, 36], [63.5, 60], [54, 60]]), "colours": "any", "pivot": pv(59, 38), "parent": None, "z": 0},
            {"name": "hind_f", "keep_top": 6, "poly": sh([[38, 36], [56, 36], [56, 60], [38, 60]]), "colours": "any", "pivot": pv(46, 38), "parent": None, "z": 0},
            {"name": "hind_n", "keep_top": 6, "poly": sh([[25, 37], [37.9, 37], [37.9, 60], [25, 60]]), "colours": "not_orange", "pivot": pv(31, 39), "parent": None, "z": 0},
            {"name": "tail", "poly": sh([[12, 34], [28, 34], [28, 48], [12, 48]]), "colours": "any", "pivot": pv(27, 40), "parent": "body", "z": 0},
            {"name": "body", "poly": None, "pivot": pv(45, 38), "parent": None, "z": 1},
        ],
        "frames": frames,
    }
    if ground is not None:
        r["ground"] = ground
    return r


def fr(body=(0, 0, 0), head=0, tail=0, hn=(0, 0, 0), hf=(0, 0, 0), fn=(0, 0, 0), ff=(0, 0, 0), smear=0, dust=0) -> dict:
    """body = (rot, dx, dy); legs = (rot, dx, dy) about their hip / shoulder; head / tail = rot. smear: speed streaks behind (1-2); dust: snow kicked up (1-2)."""
    def t(v):
        return {"rot": v[0], "dx": v[1], "dy": v[2]}
    return {"body": t(body), "head": {"rot": head}, "tail": {"rot": tail}, "hind_n": t(hn), "hind_f": t(hf), "fore_n": t(fn), "fore_f": t(ff), "_smear": smear, "_dust": dust}


IDLE_TAIL = [0, 4, 8, 10, 8, 4, 0, -4]
IDLE_HEAD = [0, 0, -2, -3, -3, -2, 0, 2]
IDLE_DY = [0, 0, 1, 1, 1, 1, 0, 0]
IDLE = [fr(body=(0, 0, IDLE_DY[i]), head=IDLE_HEAD[i], tail=IDLE_TAIL[i]) for i in range(8)]
IDLE_H = [4] * 8

# the trot: diagonal pairs (fore_n + hind_f, fore_f + hind_n); a planted leg sweeps -28 .. +28 deg over 4 drawings (16 ticks, ~26 px at his 96 px/s: no skating), then swings back lifted
STANCE = [-28, -9, 9, 28]
SWING = [14, -4, -18, -27]
LIFT = [-2, -3, -3, -1]
WALK = []
for k in range(8):
    a_pair = (k % 8)
    def leg(phase: int):
        i = (k + phase) % 8
        return (STANCE[i], 0, 0) if i < 4 else (SWING[i - 4], 0, LIFT[i - 4])
    p1, p2 = leg(0), leg(4)
    WALK.append(fr(body=(0, 0, 0 if k % 4 in (1, 2) else 1), head=[0, -1, -2, -1, 0, 1, 2, 1][k], tail=[0, 5, 9, 5, 0, -5, -9, -5][k], fn=p1, hf=p1, ff=p2, hn=p2))
WALK_H = [4] * 8

TELL = [
    fr(body=(1, 0, 1), head=3, tail=4, hn=(-2, 0, 0), fn=(-1, 0, 0)),
    fr(body=(2, 0, 3), head=7, tail=8, hn=(-6, 0, 0), fn=(-4, 0, 0)),
    fr(body=(3, 0, 5), head=10, tail=12, hn=(-10, 0, 0), fn=(-6, 0, 0), hf=(-8, 0, 0), ff=(-4, 0, 0)),
    fr(body=(4, 0, 6), head=13, tail=16, hn=(-14, 0, 0), fn=(-8, 0, 0), hf=(-12, 0, 0), ff=(-6, 0, 0)),
    fr(body=(5, 0, 7), head=15, tail=19, hn=(-17, 0, 0), fn=(-9, 0, 0), hf=(-14, 0, 0), ff=(-8, 0, 0)),
    fr(body=(5, 0, 8), head=16, tail=22, hn=(-18, 0, 0), fn=(-10, 0, 0), hf=(-15, 0, 0), ff=(-8, 0, 0)),
]
TELL_H = [4, 4, 4, 3, 3, 12]

STRIKE = [
    fr(body=(-10, 2, -1), head=-6, tail=16, hn=(62, 0, 0), hf=(56, 0, 0), fn=(-48, 0, 0), ff=(-44, 0, 0), smear=1),   # 0 the launch (a 2-tick ghost smear trails it)
    fr(body=(-3, 2, -2), head=-2, tail=20, hn=(82, 0, 0), hf=(78, 0, 0), fn=(-78, 0, 0), ff=(-74, 0, 0)),             # 1 stretched out: forelegs reach, hind legs trail, no paw down
    fr(body=(0, 2, -2), head=2, tail=22, hn=(86, 0, 0), hf=(82, 0, 0), fn=(-84, 0, 0), ff=(-80, 0, 0)),               # 2 the long low flight
    fr(body=(6, 1, -1), head=8, tail=16, hn=(58, 0, 0), hf=(52, 0, 0), fn=(-64, 0, 0), ff=(-58, 0, 0)),               # 3 reaching for the landing
]
STRIKE_H = [2, 10, 12, 10]

RECOVER = [
    fr(body=(4, 0, 6), head=12, tail=14, hn=(-14, 0, 0), fn=(-8, 0, 0), hf=(-12, 0, 0), ff=(-6, 0, 0), dust=2),
    fr(body=(3, 0, 5), head=9, tail=12, hn=(-10, 0, 0), fn=(-6, 0, 0), hf=(-8, 0, 0), ff=(-4, 0, 0), dust=1),
    fr(body=(2, 0, 3), head=6, tail=9, hn=(-6, 0, 0), fn=(-4, 0, 0), hf=(-5, 0, 0), ff=(-2, 0, 0)),
    fr(body=(1, 0, 2), head=3, tail=6, hn=(-3, 0, 0), fn=(-2, 0, 0)),
    fr(body=(0, 0, 1), head=-3, tail=4),
    fr(body=(0, 0, 0), head=5, tail=0),
    fr(body=(0, 0, 1), head=-4, tail=-4),
    fr(body=(0, 0, 0), head=3, tail=2),
    fr(body=(0, 0, 0), head=-2, tail=-2),
]
RECOVER_H = [10] + [4] * 8

HURT = [
    fr(body=(-6, -3, 0), head=-10, tail=18, hn=(8, 0, 0), fn=(-6, 0, 0)),
    fr(body=(-8, -4, 0), head=-14, tail=22, hn=(10, 0, 0), fn=(-8, 0, 0)),
    fr(body=(-3, -2, 0), head=-5, tail=10, hn=(4, 0, 0), fn=(-3, 0, 0)),
    fr(body=(-1, 0, 0), head=-2, tail=4),
]
HURT_H = [4, 4, 4, 4]
HURT_B = [  # a blow from behind: the body is shoved forward, the head jerks down and out, the tail whips the other way
    fr(body=(5, 3, 0), head=8, tail=-14, hn=(-8, 0, 0), fn=(6, 0, 0)),
    fr(body=(7, 4, 0), head=11, tail=-18, hn=(-10, 0, 0), fn=(8, 0, 0)),
    fr(body=(3, 2, 0), head=4, tail=-8, hn=(-4, 0, 0), fn=(3, 0, 0)),
    fr(body=(1, 0, 0), head=2, tail=-3),
]

DEATH = [
    fr(body=(-8, -4, 0), head=-14, tail=22, hn=(10, 0, 0), fn=(-8, 0, 0)),
    fr(body=(-4, -3, 3), head=-6, tail=14, hn=(4, 0, 0), fn=(-4, 0, 0), hf=(4, 0, 0)),
    fr(body=(2, -2, 6), head=6, tail=8, hn=(-6, 0, 0), fn=(-8, 0, 0), hf=(-6, 0, 0), ff=(-4, 0, 0)),
    fr(body=(7, -1, 9), head=13, tail=2, hn=(-10, 0, 0), fn=(-12, 0, 0), hf=(-9, 0, 0), ff=(-8, 0, 0)),
    fr(body=(10, 0, 11), head=17, tail=-4, hn=(-14, 0, 0), fn=(-16, 0, 0), hf=(-11, 0, 0), ff=(-11, 0, 0)),
    fr(body=(11, 0, 12), head=19, tail=-8, hn=(-16, 0, 0), fn=(-18, 0, 0), hf=(-12, 0, 0), ff=(-12, 0, 0)),
    fr(body=(11, 0, 13), head=20, tail=-10, hn=(-17, 0, 0), fn=(-19, 0, 0), hf=(-12, 0, 0), ff=(-12, 0, 0)),
    fr(body=(11, 0, 13), head=20, tail=-12, hn=(-17, 0, 0), fn=(-19, 0, 0), hf=(-12, 0, 0), ff=(-12, 0, 0)),
]
DEATH_H = [4] * 8


def lift_feet(im: Image.Image, row: int) -> Image.Image:
    """The drawing moved up (never down) so its lowest opaque row is `row` (whole pixels, nothing resampled)."""
    a = np.array(im.convert("RGBA"))
    ys = np.where(a[..., 3].max(axis=1) > 0)[0]
    if len(ys) == 0 or int(ys.max()) <= row:
        return im
    d = int(ys.max()) - row
    b = np.zeros_like(a)
    b[:-d] = a[d:]
    return Image.fromarray(b)


def main() -> None:
    write = "--write" in sys.argv
    src_sheet = SHIP / "cub.png"
    src = ck.source_png(src_sheet, (96, 64), 0, 0, CELL, OFF, WORK / "src_idle_pad.png")
    ck.use_source_colours(src)
    srcim = Image.open(src).convert("RGBA")
    ys = np.where(np.array(srcim)[..., 3] > 0)[0]
    ground = int(ys.max())
    groups = [("idle", IDLE), ("walk", WALK), ("pounce_tell", TELL), ("pounce_strike", STRIKE), ("pounce_recover", RECOVER), ("hurt", HURT), ("hurt_back", HURT_B), ("death", DEATH)]
    frames: list[dict] = []
    names: list[str] = []
    for nm, fl in groups:
        frames += fl
        names += [nm] * len(fl)
    rel = str(src.relative_to(ROOT)).replace("\\", "/")
    baked = [Image.open(q).convert("RGBA") for q in bake52.bake(rig(rel, ground, frames), WORK / "bake")]
    out: dict[str, list[Image.Image]] = {n: [] for n, _ in groups}
    for i, (nm, im) in enumerate(zip(names, baked)):
        f = ck.Frame(im)
        p = frames[i]
        a = np.array(f.im)[..., 3] > 0
        xs = np.where(a.any(axis=0))[0]
        ysb = np.where(a.any(axis=1))[0]
        if nm == "pounce_strike":  # the harness straps that hung under the chest float free once the legs swing away: small orange islands (<= 8 px) go to the leg colour
            arr = np.array(f.im)
            orange = (arr[..., 0].astype(int) > arr[..., 1].astype(int) + 40) & (arr[..., 0] > 90) & (arr[..., 3] > 0)
            seen = np.zeros(orange.shape, bool)
            for yy0 in range(orange.shape[0]):
                for xx0 in range(orange.shape[1]):
                    if orange[yy0, xx0] and not seen[yy0, xx0]:
                        comp = [(yy0, xx0)]
                        seen[yy0, xx0] = True
                        k2 = 0
                        while k2 < len(comp):
                            cy, cx = comp[k2]
                            k2 += 1
                            for ny, nx in ((cy + 1, cx), (cy - 1, cx), (cy, cx + 1), (cy, cx - 1), (cy + 1, cx + 1), (cy - 1, cx - 1), (cy + 1, cx - 1), (cy - 1, cx + 1)):
                                if 0 <= ny < orange.shape[0] and 0 <= nx < orange.shape[1] and orange[ny, nx] and not seen[ny, nx]:
                                    seen[ny, nx] = True
                                    comp.append((ny, nx))
                        if len(comp) <= 8:
                            for cy, cx in comp:
                                f.put(cx, cy, (74, 78, 92))
        if p.get("_smear"):  # a SOLID stretch of the body 5 and 10 px behind it in the cub's own grey-blue coat colours (never dithered: the game's aura outlines every loose pixel in the family tan, a solid smear only gets it on its outer edge), never over the body
            body_mask = np.array(f.im)[..., 3] > 0
            hh, ww = body_mask.shape
            far = np.zeros_like(body_mask)
            near = np.zeros_like(body_mask)
            far[:, :ww - 10] = body_mask[:, 10:]
            near[:, :ww - 5] = body_mask[:, 5:]
            for y in range(hh):
                for x in range(ww):
                    if body_mask[y, x]:
                        continue
                    if near[y, x]:
                        f.put(x, y, (94, 106, 144))
                    elif far[y, x]:
                        f.put(x, y, (74, 78, 92))
        if p.get("_dust"):  # snow kicked up at the feet on a landing
            gx = int(xs.min()) + (xs.max() - xs.min()) // 2
            gy = int(ysb.max())
            n = 6 if p["_dust"] == 2 else 3
            for k in range(n):
                f.rect(gx - 14 + k * 5, gy - 2 - (k * 3) % 5, 2 if k % 2 == 0 else 1, 1, ICE_HI if k % 2 == 0 else ICE)
        out[nm].append(f.done())
        (WORK / "final").mkdir(parents=True, exist_ok=True)
        out[nm][-1].save(WORK / "final" / f"{nm}_{len(out[nm]) - 1:02d}.png")
    # the base clips go back to the shipped 96 x 64 cell
    crop = (OFF[0], OFF[1], OFF[0] + CELL_B[0], OFF[1] + CELL_B[1])
    base_idle: list[Image.Image] = []
    base_walk: list[Image.Image] = []
    for im in out["walk"]:
        arr = np.array(im)
        outside = arr.copy()
        outside[crop[1]:crop[3], crop[0]:crop[2]] = 0
        assert outside[..., 3].max() == 0, "walk pixels outside the 96 x 64 cell"
        base_walk.append(im.crop(crop))
    for im in out["idle"]:
        arr = np.array(im)
        outside = arr.copy()
        outside[crop[1]:crop[3], crop[0]:crop[2]] = 0
        assert outside[..., 3].max() == 0, "idle pixels outside the 96 x 64 cell"
        base_idle.append(im.crop(crop))
    hold_of = {"idle": IDLE_H, "walk": WALK_H, "pounce_tell": TELL_H, "pounce_strike": STRIKE_H, "pounce_recover": RECOVER_H, "hurt": HURT_H, "hurt_back": HURT_H, "death": DEATH_H}
    ck.contact_sheet(out, PROOF / "cub_r52_3x.png", PROOF / "cub_r52_sil_3x.png", scale=2, holds=hold_of)
    for nm, frs in out.items():
        print(nm, len(frs), "min neighbour diff %", round(min(ck.diff_pct(frs[i], frs[(i + 1) % len(frs)]) for i in range(len(frs) - (0 if nm == "idle" else 1))), 1), "ticks", sum(hold_of[nm]))
    if write:
        OUT.mkdir(parents=True, exist_ok=True)
        ship_j = json.loads((SHIP / "cub.json").read_text(encoding="utf-8"))
        sheet = Image.open(SHIP / "cub.png").convert("RGBA")
        keep = {nm: [sheet.crop((i * 96, int(cd["row"]) * 64, (i + 1) * 96, (int(cd["row"]) + 1) * 64)) for i in range(int(cd["frames"]))] for nm, cd in ship_j["clips"].items()}
        base_all: dict[str, list[Image.Image]] = {}
        meta: dict[str, dict] = {}
        for nm in ("idle", "walk", "tell", "attack"):  # hurt and death are the extra sheet's (it overrides the base names): not loaded twice
            if nm == "idle":
                base_all[nm] = base_idle
                meta[nm] = {"fps": 15, "loop": True, "holds": IDLE_H, "raw": True}
            elif nm == "walk":  # the rig's trot: 8 drawings x 4 ticks
                base_all[nm] = base_walk
                meta[nm] = {"fps": 15, "loop": True, "holds": WALK_H, "raw": True}
            else:  # the shipped drawing, lifted so its feet are on the anchor row (a few sit 2-3 px low)
                base_all[nm] = [lift_feet(im, ANCHOR_B[1]) for im in keep[nm]]
                meta[nm] = {"fps": int(ship_j["clips"][nm]["fps"]), "loop": bool(ship_j["clips"][nm]["loop"])}
        entry = ck.write_extra_sheet(OUT / "cub.png", base_all, CELL_B, ANCHOR_B, meta)
        base_json = {"cell": list(CELL_B), "anchor": list(ANCHOR_B), "clips": entry["clips"], "r52_bar": "full",
                     "_about": "Run 52 lane E: tools/r52e/cub52.py. idle is rig-baked on the ONE approved drawing; walk = the shipped 4 drawings at 4 ticks; the pounce clips, hurt and death are in the extra sheet."}
        for nm2, cd2 in base_json["clips"].items():
            if nm2 in ("idle", "walk"):
                cd2["freeze"] = []
            else:
                cd2.pop("holds", None)
        xclips, xcell, xanchor = trim_sheet({k: out[k] for k in ("pounce_tell", "pounce_strike", "pounce_recover", "hurt", "hurt_back", "death")}, ANCHOR)
        extra = ck.write_extra_sheet(OUT / "cub_r52.png", xclips, xcell, xanchor,
                                     {"pounce_tell": {"holds": TELL_H, "fps": 10, "loop": False, "raw": True},
                                      "pounce_strike": {"holds": STRIKE_H, "fps": 10, "loop": False, "raw": True},
                                      "pounce_recover": {"holds": RECOVER_H, "fps": 10, "loop": False, "raw": True, "loop_from": 6},
                                      "hurt": {"holds": HURT_H, "fps": 15, "loop": False},
                                      "hurt_back": {"holds": HURT_H, "fps": 15, "loop": False},
                                      "death": {"holds": DEATH_H, "fps": 15, "loop": False}})
        base_json["extra"] = [extra]
        (OUT / "cub.json").write_text(json.dumps(base_json, indent=1) + "\n", encoding="utf-8", newline="\n")
        print("wrote", OUT)


if __name__ == "__main__":
    main()
