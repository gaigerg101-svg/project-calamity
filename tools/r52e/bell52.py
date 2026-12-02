"""Run 52 lane E: the Prayer Bell to Rimefang's standard (grown from tools/r45m/rigs/bell.py: the bell swings on its yoke inside the iron frame, a pendulum on the ONE approved drawing).
python tools/r52e/bell52.py [--write]
  base sheet  (64 x 64, anchor 32,62): idle 12 drawings x 4 ticks (the bell sways +-2.5 deg on its yoke: a 48-tick period), the shipped tell / attack / hurt / death kept
  extra sheet (96 x 64, anchor 48,62):  toll_tell 7 drawings = 36 (the pendulum grows, its bronze bands go crimson, 12-tick freeze at the far end of the swing), toll_strike 4 x 2 = 8 (it swings
    down through the middle and strikes: shock crescents leave the mouth, the frame shudders), toll_settle 6 = 30 (a 12-tick end pose, then a damped swing at <= 4 ticks)
tell 36 / active 8 / recover 30, rect, knock unchanged (tests/r52_e_data_test.gd).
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

SHIP = ROOT / "assets/enemies/snow/bell"
OUT = ROOT / "assets/enemies_r52/snow/bell"
WORK = ROOT / "proofs/r52/e/work/bell"
PROOF = ROOT / "proofs/r52/e/bell"
CELL_B = (64, 64)
ANCHOR_B = (32, 62)
CELL = (96, 64)
OFF = (16, 0)
ANCHOR = (48, 62)
RED = (0xff, 0x3b, 0x2f)
CRIMSON = (0xe0, 0x31, 0x4a)
RED_DK = (0x7a, 0x3f, 0x48)
HOT = (0xff, 0x5a, 0x5a)
WHITE_HOT = (0xff, 0xd8, 0xc0)
ICE_HI = (0xf0, 0xf6, 0xff)
ICE = (0xc8, 0xd8, 0xff)
YOKE = (33.0 + OFF[0], 11.0)


def rig(src_rel: str, frames: list[dict]) -> dict:
    return {
        "source": src_rel,
        "keep_source_colours": True,
        "parts": [
            {"name": "bell", "poly": [[24.5 + OFF[0], 15.5], [47.5 + OFF[0], 15.5], [47.5 + OFF[0], 49.5], [38.5 + OFF[0], 49.5], [38.5 + OFF[0], 59], [29.5 + OFF[0], 59], [29.5 + OFF[0], 49.5], [24.5 + OFF[0], 49.5]],
             "colours": "any", "pivot": [YOKE[0], YOKE[1]], "parent": "frame", "z": 2},
            {"name": "frame", "poly": None, "pivot": [32 + OFF[0], 60], "parent": None, "z": 1},
        ],
        "frames": frames,
    }


def fr(rot: float, shake: float = 0.0, glow: float = 0.0, ring: int = 0, frot: float = 0.0, fdy: float = 0.0, crack: int = 0) -> dict:
    """rot: the bell on its yoke; shake: the frame's dx; frot / fdy: the frame (and the bell with it) tipping about its feet; crack: 0-3 dark crack pixels on the bell."""
    return {"bell": {"rot": rot}, "frame": {"dx": shake, "rot": frot, "dy": fdy}, "_glow": glow, "_ring": ring, "_crack": crack}


SWAY = [0.0, 1.0, 2.0, 2.5, 2.0, 1.0, 0.0, -1.0, -2.0, -2.5, -2.0, -1.0]
IDLE = [fr(a) for a in SWAY]
IDLE_H = [4] * 12
TELL = [fr(0, glow=0.1), fr(6, glow=0.25), fr(11, glow=0.4), fr(3, glow=0.55), fr(-8, glow=0.75), fr(-14, glow=0.95), fr(-17, glow=1.0)]
TELL_H = [4, 4, 4, 4, 4, 4, 12]
STRIKE = [fr(0, 0, 1.0, 0), fr(8, 1, 1.0, 1), fr(13, -1, 1.0, 2), fr(10, 1, 0.8, 3)]
STRIKE_H = [2, 2, 2, 2]
HURT = [fr(-9, -1), fr(12, 1), fr(-6, 0), fr(3, 0)]
HURT_H = [4, 4, 4, 4]
HURT_B = [fr(9, 1, frot=2), fr(-12, -1, frot=3), fr(6, 0, frot=1), fr(-3, 0)]  # a blow from behind: the bell swings the other way first and the frame is shoved forward
DEATH = [fr(-10, -2, 0.0, 0, 0, 0, 1), fr(20, 0, 0.0, 0, -2, 0, 2), fr(30, 0, 0.0, 0, -5, 0, 3), fr(34, 0, 0.0, 0, -9, 1, 3), fr(36, 0, 0.0, 0, -13, 2, 3),
         fr(37, 0, 0.0, 0, -16, 3, 3), fr(38, 0, 0.0, 0, -18, 4, 3), fr(38, 0, 0.0, 0, -18, 4, 3)]
DEATH_H = [4] * 8
SETTLE = [fr(8, 0, 0.3), fr(-6, 0, 0.1), fr(4, 0, 0.0), fr(-2.5, 0, 0.0), fr(1.5, 0), fr(-0.5, 0)]
SETTLE_H = [12, 4, 4, 4, 3, 3]


def arc(f: "ck.Frame", cx: float, cy: float, r: float, a0: float, a1: float, cols: list, thick: int = 1, breaks: int = 0) -> None:
    n = max(8, int(abs(a1 - a0) * 1.6))
    for i in range(n + 1):
        if breaks and (i * (breaks + 1) * 2 // max(1, n)) % 2 == 1:
            continue
        a = math.radians(a0 + (a1 - a0) * i / n)
        for t in range(thick):
            rr = r - t
            f.put(round(cx + rr * math.cos(a)), round(cy - rr * math.sin(a)), cols[min(t, len(cols) - 1)])


def main() -> None:
    write = "--write" in sys.argv
    src = ck.source_png(SHIP / "bell.png", (64, 64), 0, 0, CELL, OFF, WORK / "src_idle.png")
    ck.use_source_colours(src)
    rel = str(src.relative_to(ROOT)).replace("\\", "/")
    groups = [("idle", IDLE), ("toll_tell", TELL), ("toll_strike", STRIKE), ("toll_settle", SETTLE), ("hurt", HURT), ("hurt_back", HURT_B), ("death", DEATH)]
    frames: list[dict] = []
    names: list[str] = []
    for nm, fl in groups:
        frames += fl
        names += [nm] * len(fl)
    baked = ck.bake(rig(rel, frames), WORK / "bake")
    out: dict[str, list[Image.Image]] = {n: [] for n, _ in groups}
    for i, (nm, im) in enumerate(zip(names, baked)):
        f = ck.Frame(im)
        p = frames[i]
        g = float(p["_glow"])
        if g > 0:
            cnt = [0]

            def to_red(r: int, gg: int, b: int, g=g):
                if r > gg + 18 and r > 110:
                    cnt[0] += 1
                    lum = r + gg
                    col = RED if lum > 300 else (CRIMSON if lum > 200 else RED_DK)
                    return col if (cnt[0] % 100) < g * 100 else None
                return None
            f.recolour((24 + OFF[0], 16, 49 + OFF[0], 60), to_red)
        ring = int(p["_ring"])
        if ring:
            for side in (-1, 1):
                cx = 33 + OFF[0] + side * 15
                a0, a1 = (-30, 75) if side > 0 else (105, 210)
                if ring == 1:
                    arc(f, cx, 49, 6, a0, a1, [WHITE_HOT, HOT], thick=2)
                elif ring == 2:
                    arc(f, cx, 49, 6, a0, a1, [HOT, RED_DK], thick=1)
                    arc(f, cx, 49, 11, a0 + 6, a1 - 6, [ICE_HI, ICE], thick=2)
                else:
                    arc(f, cx, 49, 11, a0 + 6, a1 - 6, [ICE], thick=1)  # solid arcs (a dotted line is a walk fail class): the wave thins and shortens as it dies
                    arc(f, cx, 49, 16, a0 + 22, a1 - 22, [ICE_HI, ICE], thick=2)
        cr = int(p.get("_crack", 0))
        if cr:  # dark cracks across the bell's shoulder, spreading (whole pixels, the drawing's own ink)
            pts = [(40, 22), (41, 23), (41, 24), (42, 25), (42, 26), (43, 27), (43, 28), (44, 29), (38, 30), (39, 31), (39, 32), (40, 33), (46, 24), (47, 25), (47, 26)]
            for (x, y) in pts[:5 * cr]:
                f.put(x + OFF[0], y, ck.INK)
        out[nm].append(f.done())
    crop = (OFF[0], 0, OFF[0] + CELL_B[0], CELL_B[1])
    base_idle: list[Image.Image] = []
    for im in out["idle"]:
        arr = np.array(im)
        o = arr.copy()
        o[:, crop[0]:crop[2]] = 0
        assert o[..., 3].max() == 0, "idle pixels outside the 64 cell"
        base_idle.append(im.crop(crop))
    hold_of = {"idle": IDLE_H, "toll_tell": TELL_H, "toll_strike": STRIKE_H, "toll_settle": SETTLE_H, "hurt": HURT_H, "hurt_back": HURT_H, "death": DEATH_H}
    ck.contact_sheet(out, PROOF / "bell_r52_3x.png", PROOF / "bell_r52_sil_3x.png", scale=2, holds=hold_of)
    for nm, frs in out.items():
        print(nm, len(frs), "min neighbour diff %", round(min(ck.diff_pct(frs[i], frs[(i + 1) % len(frs)]) for i in range(len(frs) - (0 if nm == "idle" else 1))), 1), "ticks", sum(hold_of[nm]))
    if write:
        OUT.mkdir(parents=True, exist_ok=True)
        ship_j = json.loads((SHIP / "bell.json").read_text(encoding="utf-8"))
        sheet = Image.open(SHIP / "bell.png").convert("RGBA")
        keep = {nm: [sheet.crop((i * 64, int(cd["row"]) * 64, (i + 1) * 64, (int(cd["row"]) + 1) * 64)) for i in range(int(cd["frames"]))] for nm, cd in ship_j["clips"].items()}
        base_all: dict[str, list[Image.Image]] = {}
        meta: dict[str, dict] = {}
        for nm in ("idle", "tell", "attack"):  # hurt / death are the extra sheet's
            if nm == "idle":
                base_all[nm] = base_idle
                meta[nm] = {"fps": 15, "loop": True, "holds": IDLE_H, "raw": True}
            else:
                base_all[nm] = keep[nm]
                meta[nm] = {"fps": int(ship_j["clips"][nm]["fps"]), "loop": bool(ship_j["clips"][nm]["loop"])}
        entry = ck.write_extra_sheet(OUT / "bell.png", base_all, CELL_B, ANCHOR_B, meta)
        base_json = {"cell": list(CELL_B), "anchor": list(ANCHOR_B), "clips": entry["clips"], "r52_bar": "full",
                     "_about": "Run 52 lane E: tools/r52e/bell52.py. idle is the rig's yoke swing (4 ticks a drawing); the toll clips are in the extra sheet; hurt and death are rig clips in the extra sheet (the frame tips over, the bell cracks)."}
        for nm2, cd2 in base_json["clips"].items():
            if nm2 == "idle":
                cd2["freeze"] = []
            else:
                cd2.pop("holds", None)
        xclips, xcell, xanchor = trim_sheet({k: out[k] for k in ("toll_tell", "toll_strike", "toll_settle", "hurt", "hurt_back", "death")}, ANCHOR)
        extra = ck.write_extra_sheet(OUT / "bell_r52.png", xclips, xcell, xanchor,
                                     {"toll_tell": {"holds": TELL_H, "fps": 10, "loop": False, "raw": True},
                                      "toll_strike": {"holds": STRIKE_H, "fps": 10, "loop": False, "raw": True},
                                      "toll_settle": {"holds": SETTLE_H, "fps": 10, "loop": False, "raw": True},
                                      "hurt": {"holds": HURT_H, "fps": 15, "loop": False},
                                      "hurt_back": {"holds": HURT_H, "fps": 15, "loop": False},
                                      "death": {"holds": DEATH_H, "fps": 15, "loop": False}})
        base_json["extra"] = [extra]
        (OUT / "bell.json").write_text(json.dumps(base_json, indent=1) + "\n", encoding="utf-8", newline="\n")
        # the R45 sheet is no longer needed in the R52 dir (the bell's redone clips are bell_r52.png)
        old = OUT / "bell_r45.png"
        if old.exists():
            old.unlink()
        imp = OUT / "bell_r45.png.import"
        if imp.exists():
            imp.unlink()
        print("wrote", OUT)


if __name__ == "__main__":
    main()
