"""Run 52 lane E: the Glacier Tortoise to Rimefang's standard: a NEW rig (clipkit + bake52) cut from the ONE approved idle drawing: head (behind the shell: it draws in and out), four planted legs, shell (body).
python tools/r52e/tortoise52.py [--write]      (run tools/r52e/cheap_pass.py snow tortoise first: the base clips come from it)
  base sheet  (112 x 48, anchor 37,44): idle 8 x 4 ticks (the shell breathes, the head bobs), walk 8 x 4 (a lateral-sequence plod, 24 px/s), the shipped tell / strike / open kept (the cheaper pass)
  extra sheet (trimmed): snap_tell 7 drawings = 36 (the head draws into the shell, the lava cracks go from ember to crimson, a 12-tick freeze), snap_strike 3 x 4 = 12 (the neck shoots out: a dressed neck),
    snap_recover 10 = 60 (a 12-tick end pose with the head out and the shell hot, the head draws back over six drawings, a breathing loop), hurt 4, death 8
tell 36 / active 12 / recover 60, rect, knock unchanged (tests/r52_e_data_test.gd).
"""
from __future__ import annotations

import json
import math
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

SHIP = ROOT / "assets/enemies/snow/tortoise"
OUT = ROOT / "assets/enemies_r52/snow/tortoise"
WORK = ROOT / "proofs/r52/e/work/tortoise"
PROOF = ROOT / "proofs/r52/e/tortoise"
CELL_B = (112, 48)
ANCHOR_B = (37, 44)
CELL = (144, 80)
OFF = (16, 24)
ANCHOR = (53, 68)
ICE_HI = (0xf0, 0xf6, 0xff)
ICE = (0xc8, 0xd8, 0xff)
RED = (0xff, 0x3b, 0x2f)
CRIMSON = (0xe0, 0x31, 0x4a)
RED_DK = (0x7a, 0x3f, 0x48)
HOT = (0xff, 0x5a, 0x5a)


def sh(poly: list[list[float]]) -> list[list[float]]:
    return [[x + OFF[0], y + OFF[1]] for x, y in poly]


def pv(x: float, y: float) -> list[float]:
    return [x + OFF[0], y + OFF[1]]


def rig(src_rel: str, ground: int | None, frames: list[dict]) -> dict:
    r = {
        "source": src_rel,
        "keep_source_colours": True,
        "parts": [
            {"name": "head", "poly": sh([[47, 18], [80, 18], [80, 33.4], [47, 33.4]]), "colours": "any", "pivot": pv(50, 28), "parent": None, "z": 0},
            {"name": "fore_f", "keep_top": 5, "poly": sh([[49.5, 33], [62, 33], [62, 48], [49.5, 48]]), "colours": "any", "pivot": pv(54, 34), "parent": None, "z": 0},
            {"name": "fore_n", "keep_top": 5, "poly": sh([[36, 31], [49.4, 31], [49.4, 48], [36, 48]]), "colours": "any", "pivot": pv(42, 32), "parent": None, "z": 0},
            {"name": "hind_f", "keep_top": 5, "poly": sh([[27.5, 35], [35.9, 35], [35.9, 48], [27.5, 48]]), "colours": "any", "pivot": pv(31, 36), "parent": None, "z": 0},
            {"name": "hind_n", "keep_top": 5, "poly": sh([[10, 32], [27.4, 32], [27.4, 48], [10, 48]]), "colours": "any", "pivot": pv(19, 33), "parent": None, "z": 0},
            {"name": "body", "poly": None, "pivot": pv(30, 34), "parent": None, "z": 1},
        ],
        "frames": frames,
    }
    if ground is not None:
        r["ground"] = ground
    return r


def fr(body=(0, 0, 0), head=(0, 0), hn=(0, 0, 0), hf=(0, 0, 0), fn=(0, 0, 0), ff=(0, 0, 0), glow=0.0, neck=0, dust=0) -> dict:
    """body = (rot, dx, dy); head = (dx, dy) (it draws in behind the shell and shoots out); legs = (rot, dx, dy); glow: 0..1 the lava cracks toward crimson; neck: px of neck to dress between the shell and the head."""
    def t(v):
        return {"rot": v[0], "dx": v[1], "dy": v[2]}
    return {"body": t(body), "head": {"dx": head[0], "dy": head[1]}, "hind_n": t(hn), "hind_f": t(hf), "fore_n": t(fn), "fore_f": t(ff), "_glow": glow, "_neck": neck, "_dust": dust}


IDLE = [fr(body=(0, 0, [0, 0, 1, 1, 1, 1, 0, 0][i]), head=([0, 1, 1, 2, 2, 1, 1, 0][i], [0, 0, 0, 1, 0, 0, 1, 1][i])) for i in range(8)]
IDLE_H = [4] * 8

STANCE = [-9, -4.5, 0, 4.5, 9]
SWING = [4, -4, -9]
LIFT = [-2, -3, -1]


def leg(k: int, phase: int):
    i = (k + phase) % 8
    return (STANCE[i], 0, 0) if i < 5 else (SWING[i - 5], 0, LIFT[i - 5])


WALK = [fr(body=(0, 0, 0 if k % 2 else 1), head=([0, 1, 2, 1, 0, 0, 1, 1][k], 0), hn=leg(k, 6), fn=leg(k, 0), hf=leg(k, 2), ff=leg(k, 4)) for k in range(8)]
WALK_H = [4] * 8

TELL = [
    fr(body=(0, 0, 1), head=(-1, 0), glow=0.1),
    fr(body=(0, 0, 1), head=(-3, 0), glow=0.25),
    fr(body=(0, 0, 1), head=(-5, 0), glow=0.4),
    fr(body=(0, 0, 2), head=(-7, 0), glow=0.6),
    fr(body=(0, 0, 2), head=(-9, 0), glow=0.8),
    fr(body=(0, 0, 2), head=(-10, 0), glow=0.95),
    fr(body=(0, 0, 2), head=(-11, 0), glow=1.0),
]
TELL_H = [4, 4, 4, 4, 4, 4, 12]
STRIKE = [
    fr(body=(1, 1, 0), head=(6, 0), glow=1.0, neck=6),
    fr(body=(2, 2, 0), head=(14, 0), glow=1.0, neck=14),
    fr(body=(2, 2, 0), head=(16, 0), glow=0.9, neck=16),
]
STRIKE_H = [4, 4, 4]
RECOVER = [
    fr(body=(2, 1, 0), head=(11, 0), glow=0.8, neck=11, dust=1),
    fr(body=(2, 1, 0), head=(9, 0), glow=0.6, neck=9),
    fr(body=(1, 1, 0), head=(7, 0), glow=0.45, neck=7),
    fr(body=(1, 0, 0), head=(5, 0), glow=0.3, neck=5),
    fr(body=(0, 0, 1), head=(3, 0), glow=0.2, neck=3),
    fr(body=(0, 0, 1), head=(1, 0), glow=0.12),
    fr(body=(0, 0, 0), head=(-1, 0), glow=0.05),
    fr(body=(0, 0, 1), head=(1, 0)),
    fr(body=(0, 0, 1), head=(1, 1)),
    fr(body=(0, 0, 0), head=(0, 0)),
]
RECOVER_H = [12, 4, 4, 4, 4, 4, 4, 4, 4, 4]  # 48 ticks, then the last 4 drawings loop to the 60
HURT = [
    fr(body=(0, -2, 1), head=(-9, 0), glow=0.3),
    fr(body=(0, -3, 2), head=(-11, 0), glow=0.4),
    fr(body=(0, -1, 1), head=(-6, 0), glow=0.2),
    fr(body=(0, 0, 0), head=(-2, 0)),
]
HURT_H = [4, 4, 4, 4]
HURT_B = [  # a blow from behind: the shell is shoved forward and the head shoots OUT (a front blow draws it in)
    fr(body=(0, 2, 1), head=(7, 0), glow=0.3),
    fr(body=(0, 3, 2), head=(9, 0), glow=0.4),
    fr(body=(0, 1, 1), head=(5, 0), glow=0.2),
    fr(body=(0, 0, 0), head=(2, 0)),
]
DEATH = [
    fr(body=(0, -2, 1), head=(-9, 0), glow=0.5),
    fr(body=(0, -1, 2), head=(-4, 1), glow=0.4, hn=(4, 0, 0), fn=(-4, 0, 0)),
    fr(body=(1, 0, 4), head=(2, 3), glow=0.3, hn=(8, 0, 0), fn=(-8, 0, 0), hf=(6, 0, 0), ff=(-6, 0, 0), neck=2),
    fr(body=(1, 0, 6), head=(6, 5), glow=0.25, hn=(12, 0, 0), fn=(-12, 0, 0), hf=(9, 0, 0), ff=(-9, 0, 0), neck=6),
    fr(body=(1, 0, 7), head=(9, 7), glow=0.2, hn=(15, 0, 0), fn=(-15, 0, 0), hf=(11, 0, 0), ff=(-11, 0, 0), neck=9),
    fr(body=(1, 0, 8), head=(11, 8), glow=0.12, hn=(17, 0, 0), fn=(-17, 0, 0), hf=(12, 0, 0), ff=(-12, 0, 0), neck=11),
    fr(body=(1, 0, 8), head=(12, 9), glow=0.06, hn=(18, 0, 0), fn=(-18, 0, 0), hf=(13, 0, 0), ff=(-13, 0, 0), neck=12),
    fr(body=(1, 0, 8), head=(12, 9), glow=0.0, hn=(18, 0, 0), fn=(-18, 0, 0), hf=(13, 0, 0), ff=(-13, 0, 0), neck=12),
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


CRACK_RAMP = [RED_DK, CRIMSON, RED, HOT]
NECK = [(0x58, 0x54, 0x66), (0x6e, 0x6a, 0x7c), (0x8a, 0x86, 0x98)]


def crack_pixels(f: "ck.Frame", box, glow: float) -> None:
    """The shell's lava cracks (orange / brown ember pixels) go toward crimson as `glow` rises: every pixel keeps its place, a share of them (by glow) takes the crimson ramp."""
    cnt = [0]

    def fn(r: int, g: int, b: int):
        if r > g + 28 and r > 90:
            cnt[0] += 1
            lum = r + g
            col = HOT if lum > 330 else (RED if lum > 250 else (CRIMSON if lum > 190 else RED_DK))
            return col if (cnt[0] % 100) < glow * 100 else None
        return None
    f.recolour(box, fn)


NECK_RAMP = [(56, 51, 69), (95, 84, 101), (141, 117, 120), (168, 148, 156)]  # the head's own skin: underside shadow, dark, mid, light


def neck_band(f: "ck.Frame", x0: int, x1: int, y_shell: int, y_head: int) -> None:
    """The stretched neck from the shell's edge (x0) to the head (x1): thick at the shell (8 rows), thinner behind the head (5), a downward sag of 2 px in the middle (a slight arc), a light back and a darker
    underside in the head's own skin ramp, a wrinkle fold every ~4 columns (leaning with the arc), ink above and below. Drawn behind whatever is already there."""
    n = max(1, x1 - x0)
    for xx in range(x0, x1 + 1):
        t = (xx - x0) / n
        thick = round(9 + (5 - 9) * t)
        yc = y_shell + (y_head - y_shell) * t + 3.0 * math.sin(math.pi * t)
        top = int(round(yc - thick / 2.0))
        fold = ((xx - x0 + 1) % 4 == 0)
        for r in range(thick):
            q = r / max(1, thick - 1)  # 0 = back (top), 1 = underside
            k = 3 if q < 0.25 else (2 if q < 0.55 else (1 if q < 0.85 else 0))
            if fold and k > 0:
                k -= 1
            f.put(xx, top + r, NECK_RAMP[k], under=True)
        f.put(xx, top - 1, ck.INK, under=True)
        f.put(xx, top + thick, ck.INK, under=True)


def main() -> None:
    write = "--write" in sys.argv
    src = ck.source_png(SHIP / "tortoise.png", CELL_B, 0, 0, CELL, OFF, WORK / "src_idle_pad.png")
    ck.use_source_colours(src)
    srcim = Image.open(src).convert("RGBA")
    ys = np.where(np.array(srcim)[..., 3] > 0)[0]
    ground = int(ys.max())
    groups = [("idle", IDLE), ("walk", WALK), ("snap_tell", TELL), ("snap_strike", STRIKE), ("snap_recover", RECOVER), ("hurt", HURT), ("hurt_back", HURT_B), ("death", DEATH)]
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
        if p["_glow"] > 0:
            crack_pixels(f, (OFF[0] + 8, OFF[1] + 4, OFF[0] + 56, OFF[1] + 36), float(p["_glow"]))
        if p["_neck"]:
            neck_band(f, OFF[0] + 47, OFF[0] + 47 + int(p["head"]["dx"]), OFF[1] + 27, OFF[1] + 27 + int(p["head"]["dy"]))
        if p.get("_dust"):
            gx = int(np.where((np.array(f.im)[..., 3] > 0).any(axis=0))[0].mean())
            gy = int(np.where((np.array(f.im)[..., 3] > 0).any(axis=1))[0].max())
            for k in range(5):
                f.rect(gx - 14 + k * 6, gy - 2 - (k * 3) % 5, 2 if k % 2 == 0 else 1, 1, ICE_HI if k % 2 == 0 else ICE)
        out[nm].append(f.done())
        (WORK / "final").mkdir(parents=True, exist_ok=True)
        out[nm][-1].save(WORK / "final" / f"{nm}_{len(out[nm]) - 1:02d}.png")
    crop = (OFF[0], OFF[1] + 0, OFF[0] + CELL_B[0], OFF[1] + CELL_B[1])
    base_clips: dict[str, list[Image.Image]] = {}
    for nm in ("idle", "walk"):
        cl = []
        for im in out[nm]:
            arr = np.array(im)
            o = arr.copy()
            o[crop[1]:crop[3], crop[0]:crop[2]] = 0
            assert o[..., 3].max() == 0, nm + ": pixels outside the 112 x 48 cell"
            cl.append(im.crop(crop))
        base_clips[nm] = cl
    hold_of = {"idle": IDLE_H, "walk": WALK_H, "snap_tell": TELL_H, "snap_strike": STRIKE_H, "snap_recover": RECOVER_H, "hurt": HURT_H, "hurt_back": HURT_H, "death": DEATH_H}
    ck.contact_sheet(out, PROOF / "tortoise_r52_3x.png", PROOF / "tortoise_r52_sil_3x.png", scale=2, holds=hold_of)
    for nm, frs in out.items():
        print(nm, len(frs), "min neighbour diff %", round(min(ck.diff_pct(frs[i], frs[(i + 1) % len(frs)]) for i in range(len(frs) - (0 if nm in ("idle", "walk") else 1))), 1), "ticks", sum(hold_of[nm]))
    if write:
        dst = OUT
        j = json.loads((dst / "tortoise.json").read_text(encoding="utf-8"))
        assert j.get("r52_bar") in ("cheap", "full"), "run tools/r52e/cheap_pass.py snow tortoise first"
        # the base sheet: idle + walk are the rig's (8 drawings each); the shipped tell / strike / open / hurt / death stay for a row combination with R45 OFF
        old = Image.open(dst / "tortoise.png").convert("RGBA")
        cw, ch = j["cell"]
        keep = {nm: [old.crop((i * cw, int(cd["row"]) * ch, (i + 1) * cw, (int(cd["row"]) + 1) * ch)) for i in range(int(cd["frames"]))] for nm, cd in j["clips"].items() if nm not in ("idle", "walk")}
        ncw, nch = CELL_B  # the base cell may have been trimmed by the cheaper pass: the rig drawings are placed back on the shipped 112 x 48 cell, so rebuild every base clip on it
        ship_j = json.loads((SHIP / "tortoise.json").read_text(encoding="utf-8"))
        ship = Image.open(SHIP / "tortoise.png").convert("RGBA")
        base_all: dict[str, list[Image.Image]] = {}
        meta: dict[str, dict] = {}
        for nm in ("idle", "walk", "tell", "strike", "open"):
            if nm in base_clips:
                base_all[nm] = base_clips[nm]
                meta[nm] = {"fps": 15, "loop": True, "holds": IDLE_H, "raw": True}
            else:
                cd = ship_j["clips"][nm]
                base_all[nm] = [ship.crop((i * ncw, int(cd["row"]) * nch, (i + 1) * ncw, (int(cd["row"]) + 1) * nch)) for i in range(int(cd["frames"]))]
                meta[nm] = {"fps": int(cd["fps"]), "loop": bool(cd["loop"])}
        base_all, bcell, banchor = trim_sheet(base_all, ANCHOR_B)  # the base cell trimmed too (first-use cost follows the cell area)
        entry = ck.write_extra_sheet(dst / "tortoise.png", base_all, bcell, banchor, meta)
        j["cell"], j["anchor"], j["clips"] = list(bcell), list(banchor), entry["clips"]
        for nm2, cd2 in j["clips"].items():
            if nm2 in ("idle", "walk"):
                cd2["freeze"] = []
            else:
                cd2.pop("holds", None)
        xclips, xcell, xanchor = trim_sheet({k: out[k] for k in ("snap_tell", "snap_strike", "snap_recover", "hurt", "hurt_back", "death")}, ANCHOR)
        extra = ck.write_extra_sheet(dst / "tortoise_r52.png", xclips, xcell, xanchor,
                                     {"snap_tell": {"holds": TELL_H, "fps": 10, "loop": False, "raw": True},
                                      "snap_strike": {"holds": STRIKE_H, "fps": 10, "loop": False, "raw": True},
                                      "snap_recover": {"holds": RECOVER_H, "fps": 10, "loop": False, "raw": True, "loop_from": 6},
                                      "hurt": {"holds": HURT_H, "fps": 15, "loop": False},
                                      "hurt_back": {"holds": HURT_H, "fps": 15, "loop": False},
                                      "death": {"holds": DEATH_H, "fps": 15, "loop": False}})
        j["extra"] = [extra]
        j["r52_bar"] = "full"
        j["_about"] = "Run 52 lane E: tools/r52e/tortoise52.py: idle / walk / the snap clips / hurt / death are rig-baked on the ONE approved drawing; the shipped tell / strike / open stay for a row combination with R45 OFF."
        (dst / "tortoise.json").write_text(json.dumps(j, indent=1) + "\n", encoding="utf-8", newline="\n")
        for oldp in ("tortoise_r45.png", "tortoise_r45.png.import"):
            q = dst / oldp
            if q.exists():
                q.unlink()
        print("wrote", dst)


if __name__ == "__main__":
    main()
