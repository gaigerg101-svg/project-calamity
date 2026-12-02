"""Run 45 lane M: the Prayer Bell's toll, authored on the rig: the bell swings on its yoke (a pendulum that grows through the 36-tick tell, rim going crimson), swings down through
the middle and strikes (the clapper's side flashes, shock arcs leave both sides of the mouth, the iron frame shudders), then settles on a damped swing.
python tools/r45m/rigs/bell.py [--write]
"""
from __future__ import annotations

import json
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import clipkit as ck  # noqa: E402
from PIL import Image  # noqa: E402

ROOT = ck.ROOT
SHEET = ROOT / "assets/enemies/snow/bell/bell.png"
SHEET_JSON = ROOT / "assets/enemies/snow/bell/bell.json"
WORK = ROOT / "proofs/r45/m/work/bell"
PROOF = ROOT / "proofs/r45/m/bell"
CELL = (64, 64)
ANCHOR = tuple(json.loads(SHEET_JSON.read_text(encoding="utf-8"))["anchor"])

RED = (0xff, 0x3b, 0x2f)
CRIMSON = (0xe0, 0x31, 0x4a)
RED_DK = (0x7a, 0x3f, 0x48)
HOT = (0xff, 0x5a, 0x5a)
WHITE_HOT = (0xff, 0xd8, 0xc0)
ICE_HI = (0xf0, 0xf6, 0xff)
ICE = (0xc8, 0xd8, 0xff)

YOKE = (33.0, 11.0)


def rig(src_rel: str, frames: list[dict]) -> dict:
    return {
        "source": src_rel,
        "keep_source_colours": True,
        "parts": [
            {"name": "bell", "poly": [[24.5, 15.5], [47.5, 15.5], [47.5, 49.5], [38.5, 49.5], [38.5, 59], [29.5, 59], [29.5, 49.5], [24.5, 49.5]], "colours": "any", "pivot": [YOKE[0], YOKE[1]], "parent": "frame", "z": 2},
            {"name": "frame", "poly": None, "pivot": [32, 60], "parent": None, "z": 1},
        ],
        "frames": frames,
    }


def fr(rot: float, shake: float = 0.0, glow: float = 0.0, ring: int = 0) -> dict:
    return {"bell": {"rot": rot}, "frame": {"dx": shake}, "_glow": glow, "_ring": ring}


TELL = [fr(0, glow=0.15), fr(5, glow=0.3), fr(-9, glow=0.5), fr(13, glow=0.7), fr(-16, glow=1.0), fr(-17, glow=1.0)]
STRIKE = [fr(4, 1, 1.0, 1), fr(13, -1, 1.0, 2), fr(-6, 1, 0.6, 3)]
SETTLE = [fr(8, 0, 0.2), fr(-5, 0, 0.0), fr(3, 0, 0.0), fr(-1.5, 0, 0.0), fr(0)]
HOLDS = {"toll_tell": [6, 6, 6, 6, 6, 6], "toll_strike": [2, 3, 3], "toll_settle": [8, 6, 6, 5, 5]}
META = {k: {"holds": v, "fps": 10, "loop": False} for k, v in HOLDS.items()}


def arc(f: "ck.Frame", cx: float, cy: float, r: float, a0: float, a1: float, cols: list, thick: int = 1, breaks: int = 0) -> None:
    """A SOLID arc (a pixel every ~half degree so no gaps), `thick` px, one colour per ring layer (outer to inner); `breaks` cuts it into that many chips with 2 px gaps (the last toll frame: the wave breaks up)."""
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
    src = ck.source_png(SHEET, (64, 64), 0, 0, CELL, (0, 0), WORK / "src_idle.png")
    ck.use_source_colours(src)
    rel = str(src.relative_to(ROOT)).replace("\\", "/")
    frames = TELL + STRIKE + SETTLE
    baked = ck.bake(rig(rel, frames), WORK / "bake")
    names = ["toll_tell"] * len(TELL) + ["toll_strike"] * len(STRIKE) + ["toll_settle"] * len(SETTLE)
    out: dict[str, list[Image.Image]] = {"toll_tell": [], "toll_strike": [], "toll_settle": []}
    for i, (nm, im) in enumerate(zip(names, baked)):
        f = ck.Frame(im)
        p = frames[i]
        g = float(p["_glow"])
        if g > 0:  # the bell's bronze bands and rim go crimson as the toll builds
            cnt = [0]

            def to_red(r: int, gg: int, b: int, g=g):
                if r > gg + 18 and r > 110:
                    cnt[0] += 1
                    lum = r + gg
                    col = RED if lum > 300 else (CRIMSON if lum > 200 else RED_DK)
                    return col if (cnt[0] % 100) < g * 100 else None
                return None
            f.recolour((24, 16, 49, 60), to_red)
        ring = int(p["_ring"])
        if ring:  # the toll: shock crescents leave both sides of the mouth (solid chips, they widen and thin)
            for side in (-1, 1):
                cx = 33 + side * 15
                a0, a1 = (-30, 75) if side > 0 else (105, 210)
                # frame 1 of the toll: one solid 2 px crescent hugging the mouth; frame 2: a wider 2 px crescent plus the first thin one; frame 3: the crescent breaks into a few chips
                if ring == 1:
                    arc(f, cx, 49, 6, a0, a1, [WHITE_HOT, HOT], thick=2)
                elif ring == 2:
                    arc(f, cx, 49, 6, a0, a1, [HOT, RED_DK], thick=1)
                    arc(f, cx, 49, 11, a0 + 6, a1 - 6, [ICE_HI, ICE], thick=2)
                else:
                    arc(f, cx, 49, 11, a0 + 6, a1 - 6, [ICE], thick=1, breaks=2)
                    arc(f, cx, 49, 16, a0 + 14, a1 - 14, [ICE_HI, ICE], thick=2, breaks=3)
        out[nm].append(f.done())
    ck.contact_sheet(out, PROOF / "bell_r45_3x.png", PROOF / "bell_r45_sil_3x.png", holds=HOLDS)
    ck.animatic_gif([(out["toll_tell"], HOLDS["toll_tell"]), (out["toll_strike"], HOLDS["toll_strike"]), (out["toll_settle"], HOLDS["toll_settle"])], PROOF / "bell_r45_animatic.gif")
    for nm, frs in out.items():
        print(nm, len(frs), "min neighbour diff %", round(min(ck.diff_pct(frs[i], frs[i + 1]) for i in range(len(frs) - 1)), 1))
    if write:
        entry = ck.write_extra_sheet(ROOT / "assets/enemies/snow/bell/bell_r45.png", out, CELL, ANCHOR, META)
        ck.merge_extra(SHEET_JSON, entry)
        print("wrote the extra sheet and the clip table")


if __name__ == "__main__":
    main()
