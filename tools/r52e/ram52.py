"""Run 52 lane E: the Votive Ram to Rimefang's standard: a NEW rig (clipkit + bake52) cut from the ONE approved idle drawing: head (with the horns), four legs (planted), body (+ the chain).
python tools/r52e/ram52.py [--write]
  base sheet  (96 x 64, anchor 48,62): idle 8 x 4 ticks (breath dip, head nod), walk 8 x 4 (a lateral-sequence plod: a planted leg sweeps +-9 deg over 5 drawings = his 26 px/s), the shipped tell / attack / yank kept
  extra sheet (128 x 96, anchor 64,86): charge_tell 8 drawings = 40 (head drops, a fore leg paws the snow, hind legs bunch, a 12-tick freeze), charge_strike 3 (the gallop: stretched, gathered, mid) looped at 4 ticks,
    charge_recover 9 = 70 (a 12-tick yanked-up end pose, then a head-shake loop at <= 6 ticks), hurt 4, death 8
tell 40 / active 56 / recover 70, rect, knock unchanged (tests/r52_e_data_test.gd).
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

SHIP = ROOT / "assets/enemies/snow/ram"
OUT = ROOT / "assets/enemies_r52/snow/ram"
WORK = ROOT / "proofs/r52/e/work/ram"
PROOF = ROOT / "proofs/r52/e/ram"
CELL_B = (96, 64)
ANCHOR_B = (48, 62)
CELL = (128, 96)
OFF = (16, 24)
ANCHOR = (64, 86)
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
            {"name": "head", "poly": sh([[45, 3], [81, 3], [81, 36], [62, 37], [55, 32], [45, 29]]), "colours": "any", "pivot": pv(58, 28), "parent": "body", "z": 3},
            {"name": "fore_f", "keep_top": 6, "poly": sh([[56, 36], [66, 36], [66, 62], [56, 62]]), "colours": "not_orange", "pivot": pv(60, 38), "parent": None, "z": 0},
            {"name": "fore_n", "keep_top": 6, "poly": sh([[43, 36], [55.9, 36], [55.9, 62], [43, 62]]), "colours": "not_orange", "pivot": pv(48, 38), "parent": None, "z": 0},
            {"name": "hind_f", "keep_top": 6, "poly": sh([[29, 36], [41, 36], [41, 62], [29, 62]]), "colours": "not_orange", "pivot": pv(34, 38), "parent": None, "z": 0},
            {"name": "hind_n", "keep_top": 6, "poly": sh([[17, 40], [28.9, 40], [28.9, 62], [17, 62]]), "colours": "not_orange", "pivot": pv(24, 40), "parent": None, "z": 0},
            {"name": "body", "poly": None, "pivot": pv(40, 36), "parent": None, "z": 1},
        ],
        "frames": frames,
    }
    if ground is not None:
        r["ground"] = ground
    return r


def fr(body=(0, 0, 0), head=0, hn=(0, 0, 0), hf=(0, 0, 0), fn=(0, 0, 0), ff=(0, 0, 0), dust=0) -> dict:
    """body = (rot, dx, dy); legs = (rot, dx, dy) about their hip / shoulder; head = rot. dust: snow kicked up (1-2)."""
    def t(v):
        return {"rot": v[0], "dx": v[1], "dy": v[2]}
    return {"body": t(body), "head": {"rot": head}, "hind_n": t(hn), "hind_f": t(hf), "fore_n": t(fn), "fore_f": t(ff), "_dust": dust}


IDLE_HEAD = [0, 1, 2, 3, 2, 1, 0, -1]
IDLE_DY = [0, 0, 1, 1, 1, 1, 0, 0]
IDLE = [fr(body=(0, 0, IDLE_DY[i]), head=IDLE_HEAD[i]) for i in range(8)]
IDLE_H = [4] * 8

# the plod (lateral sequence: hind_n, fore_n, hind_f, fore_f): a planted leg sweeps -9 .. +9 deg over 5 drawings (20 ticks, ~9 px at his 26 px/s), then swings back lifted over 3
STANCE = [-9, -4.5, 0, 4.5, 9]
SWING = [4, -4, -9]
LIFT = [-2, -3, -1]


def leg(k: int, phase: int):
    i = (k + phase) % 8
    return (STANCE[i], 0, 0) if i < 5 else (SWING[i - 5], 0, LIFT[i - 5])


WALK = [fr(body=(0, 0, 0 if k % 2 else 1), head=[0, 1, 2, 1, 0, -1, -2, -1][k], hn=leg(k, 6), fn=leg(k, 0), hf=leg(k, 2), ff=leg(k, 4)) for k in range(8)]
WALK_H = [4] * 8

TELL = [
    fr(body=(1, 0, 1), head=4, hn=(-3, 0, 0), hf=(-2, 0, 0), fn=(-6, 0, 0)),
    fr(body=(2, 0, 1), head=8, hn=(-6, 0, 0), hf=(-4, 0, 0), fn=(-28, 0, -2)),
    fr(body=(3, 0, 2), head=12, hn=(-9, 0, 0), hf=(-7, 0, 0), fn=(2, 0, 0)),
    fr(body=(3, 0, 2), head=16, hn=(-12, 0, 0), hf=(-9, 0, 0), fn=(-30, 0, -2)),
    fr(body=(4, 0, 3), head=19, hn=(-14, 0, 0), hf=(-11, 0, 0), fn=(4, 0, 0)),
    fr(body=(4, 0, 3), head=22, hn=(-16, 0, 0), hf=(-13, 0, 0), fn=(-32, 0, -3)),
    fr(body=(5, 0, 3), head=24, hn=(-18, 0, 0), hf=(-14, 0, 0), fn=(6, 0, 0)),
    fr(body=(5, 0, 4), head=26, hn=(-20, 0, 0), hf=(-16, 0, 0), fn=(8, 0, 0), ff=(-4, 0, 0)),
]
TELL_H = [4, 4, 4, 4, 4, 4, 4, 12]

STRIKE = [
    fr(body=(-3, 3, -3), head=8, hn=(40, 0, 0), hf=(36, 0, 0), fn=(-42, 0, 0), ff=(-36, 0, 0)),
    fr(body=(1, 1, 0), head=12, hn=(-28, 0, 0), hf=(-24, 0, 0), fn=(18, 0, 0), ff=(22, 0, 0)),
    fr(body=(-1, 2, -2), head=10, hn=(20, 0, 0), hf=(16, 0, 0), fn=(-24, 0, 0), ff=(-18, 0, 0)),
]
STRIKE_H = [4, 4, 4]

RECOVER = [
    fr(body=(-7, -2, 0), head=-9, hn=(8, 0, 0), hf=(6, 0, 0), fn=(-26, 0, -4), ff=(-20, 0, -3), dust=2),
    fr(body=(-5, -1, 0), head=-6, hn=(5, 0, 0), hf=(4, 0, 0), fn=(-14, 0, -2), ff=(-10, 0, -1), dust=1),
    fr(body=(-3, 0, 0), head=7, hn=(3, 0, 0), hf=(2, 0, 0), fn=(-6, 0, 0), ff=(-3, 0, 0)),
    fr(body=(-1, 0, 0), head=-7, hn=(1, 0, 0), fn=(-2, 0, 0)),
    fr(body=(0, 0, 0), head=6),
    fr(body=(0, 0, 1), head=-5),
    fr(body=(0, 0, 0), head=4),
    fr(body=(0, 0, 1), head=-3),
    fr(body=(0, 0, 0), head=2),
]
RECOVER_H = [12, 4, 4, 4, 4, 4, 4, 4, 4]  # 44 ticks, then the last 4 drawings loop (a head shake) to the 70

HURT = [
    fr(body=(-5, -3, 0), head=-12, hn=(6, 0, 0), fn=(-5, 0, 0)),
    fr(body=(-7, -4, 0), head=-16, hn=(8, 0, 0), fn=(-7, 0, 0)),
    fr(body=(-3, -2, 0), head=-6, hn=(3, 0, 0), fn=(-3, 0, 0)),
    fr(body=(-1, 0, 0), head=-2),
]
HURT_H = [4, 4, 4, 4]
HURT_B = [  # a blow from behind: the body lurches forward, the head drops
    fr(body=(4, 3, 0), head=10, hn=(-6, 0, 0), fn=(5, 0, 0)),
    fr(body=(6, 4, 0), head=14, hn=(-8, 0, 0), fn=(7, 0, 0)),
    fr(body=(3, 2, 0), head=5, hn=(-3, 0, 0), fn=(3, 0, 0)),
    fr(body=(1, 0, 0), head=2),
]

DEATH = [
    fr(body=(-7, -4, 0), head=-16, hn=(8, 0, 0), fn=(-7, 0, 0)),
    fr(body=(-3, -3, 3), head=-6, hn=(4, 0, 0), fn=(-4, 0, 0), hf=(3, 0, 0)),
    fr(body=(2, -2, 7), head=8, hn=(-6, 0, 0), fn=(-8, 0, 0), hf=(-6, 0, 0), ff=(-4, 0, 0)),
    fr(body=(7, -1, 11), head=16, hn=(-10, 0, 0), fn=(-12, 0, 0), hf=(-9, 0, 0), ff=(-8, 0, 0)),
    fr(body=(10, 0, 15), head=22, hn=(-14, 0, 0), fn=(-16, 0, 0), hf=(-11, 0, 0), ff=(-11, 0, 0)),
    fr(body=(11, 0, 17), head=26, hn=(-16, 0, 0), fn=(-18, 0, 0), hf=(-12, 0, 0), ff=(-12, 0, 0)),
    fr(body=(11, 0, 18), head=28, hn=(-17, 0, 0), fn=(-19, 0, 0), hf=(-12, 0, 0), ff=(-12, 0, 0)),
    fr(body=(11, 0, 18), head=28, hn=(-17, 0, 0), fn=(-19, 0, 0), hf=(-12, 0, 0), ff=(-13, 0, 0)),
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
    src_sheet = SHIP / "ram.png"
    src = ck.source_png(src_sheet, (96, 64), 0, 0, CELL, OFF, WORK / "src_idle_pad.png")
    ck.use_source_colours(src)
    srcim = Image.open(src).convert("RGBA")
    ys = np.where(np.array(srcim)[..., 3] > 0)[0]
    ground = int(ys.max())
    groups = [("idle", IDLE), ("walk", WALK), ("charge_tell", TELL), ("charge_strike", STRIKE), ("charge_recover", RECOVER), ("hurt", HURT), ("hurt_back", HURT_B), ("death", DEATH)]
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
    hold_of = {"idle": IDLE_H, "walk": WALK_H, "charge_tell": TELL_H, "charge_strike": STRIKE_H, "charge_recover": RECOVER_H, "hurt": HURT_H, "hurt_back": HURT_H, "death": DEATH_H}
    ck.contact_sheet(out, PROOF / "ram_r52_3x.png", PROOF / "ram_r52_sil_3x.png", scale=2, holds=hold_of)
    for nm, frs in out.items():
        print(nm, len(frs), "min neighbour diff %", round(min(ck.diff_pct(frs[i], frs[(i + 1) % len(frs)]) for i in range(len(frs) - (0 if nm == "idle" else 1))), 1), "ticks", sum(hold_of[nm]))
    if write:
        OUT.mkdir(parents=True, exist_ok=True)
        ship_j = json.loads((SHIP / "ram.json").read_text(encoding="utf-8"))
        sheet = Image.open(SHIP / "ram.png").convert("RGBA")
        keep = {nm: [sheet.crop((i * 96, int(cd["row"]) * 64, (i + 1) * 96, (int(cd["row"]) + 1) * 64)) for i in range(int(cd["frames"]))] for nm, cd in ship_j["clips"].items()}
        base_all: dict[str, list[Image.Image]] = {}
        meta: dict[str, dict] = {}
        for nm in ("idle", "walk", "tell", "attack", "yank"):  # hurt and death are the extra sheet's (it overrides the base names): not loaded twice
            if nm == "idle":
                base_all[nm] = base_idle
                meta[nm] = {"fps": 15, "loop": True, "holds": IDLE_H, "raw": True}
            elif nm == "walk":  # the rig's trot: 8 drawings x 4 ticks
                base_all[nm] = base_walk
                meta[nm] = {"fps": 15, "loop": True, "holds": WALK_H, "raw": True}
            else:  # the shipped drawing, lifted so its feet are on the anchor row (a few sit 2-3 px low)
                base_all[nm] = [lift_feet(im, ANCHOR_B[1]) for im in keep[nm]]
                meta[nm] = {"fps": int(ship_j["clips"][nm]["fps"]), "loop": bool(ship_j["clips"][nm]["loop"])}
        entry = ck.write_extra_sheet(OUT / "ram.png", base_all, CELL_B, ANCHOR_B, meta)
        base_json = {"cell": list(CELL_B), "anchor": list(ANCHOR_B), "clips": entry["clips"], "r52_bar": "full",
                     "_about": "Run 52 lane E: tools/r52e/ram52.py. idle and walk are rig-baked on the ONE approved drawing (4 ticks a drawing); the charge clips, hurt and death are in the extra sheet."}
        for nm2, cd2 in base_json["clips"].items():
            if nm2 in ("idle", "walk"):
                cd2["freeze"] = []
            else:
                cd2.pop("holds", None)
        xclips, xcell, xanchor = trim_sheet({k: out[k] for k in ("charge_tell", "charge_strike", "charge_recover", "hurt", "hurt_back", "death")}, ANCHOR)
        extra = ck.write_extra_sheet(OUT / "ram_r52.png", xclips, xcell, xanchor,
                                     {"charge_tell": {"holds": TELL_H, "fps": 10, "loop": False, "raw": True},
                                      "charge_strike": {"holds": STRIKE_H, "fps": 10, "loop": True, "raw": True, "loop_from": 0},
                                      "charge_recover": {"holds": RECOVER_H, "fps": 10, "loop": False, "raw": True, "loop_from": 5},
                                      "hurt": {"holds": HURT_H, "fps": 15, "loop": False},
                                      "hurt_back": {"holds": HURT_H, "fps": 15, "loop": False},
                                      "death": {"holds": DEATH_H, "fps": 15, "loop": False}})
        base_json["extra"] = [extra]
        (OUT / "ram.json").write_text(json.dumps(base_json, indent=1) + "\n", encoding="utf-8", newline="\n")
        print("wrote", OUT)


if __name__ == "__main__":
    main()
