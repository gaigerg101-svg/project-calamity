"""Run 45 lane M: the Frozen Pilgrim's shove, authored on the rig and baked (tools/rig/rig_bake.py), dressed with a crimson seam glow, an ice smear and chips.
python tools/r45m/rigs/pilgrim.py [--write]      (--write puts the extra sheet + its clip table into assets/enemies/snow/pilgrim/)
Act: tell (6 drawings, ~36 ticks: the slab is drawn back and up, he leans away, the seams of the slab go crimson), strike (3 drawings, 8 ticks: he drives the slab out;
the smear is the ice streaks behind it, the last drawing is the contact hold with chips), recover (5 drawings, 44 ticks: over-extended, the slab sinks, he drags it back).
"""
from __future__ import annotations

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import clipkit as ck  # noqa: E402
from PIL import Image  # noqa: E402

ROOT = ck.ROOT
SHEET = ROOT / "assets/enemies/snow/pilgrim/pilgrim.png"
SHEET_JSON = ROOT / "assets/enemies/snow/pilgrim/pilgrim.json"
WORK = ROOT / "proofs/r45/m/work/pilgrim"
PROOF = ROOT / "proofs/r45/m/pilgrim"
CELL = (112, 64)
OFF = (16, 0)  # the shipped 64 x 64 drawing sits 16 px in from the left: the slab needs room to the right
ANCHOR = (32 + OFF[0], 62)

ICE_HI = (0xf0, 0xf6, 0xff)
ICE = (0xc8, 0xd8, 0xff)
RED = (0xff, 0x3b, 0x2f)
RED_MID = (0x7a, 0x3f, 0x48)


def sh(poly: list[list[float]]) -> list[list[float]]:
    return [[x + OFF[0], y + OFF[1]] for x, y in poly]


def rig(src_rel: str, ground: int, frames: list[dict]) -> dict:
    return {
        "source": src_rel,
        "keep_source_colours": True,
        "ground": ground,
        "parts": [
            {"name": "head", "poly": sh([[33.5, 2], [46.4, 2], [46.4, 24.5], [40, 28], [33.5, 28]]), "colours": "any", "pivot": [38 + OFF[0], 26], "parent": "body", "z": 3},
            {"name": "slab", "poly": sh([[46.5, 8], [62, 8], [62, 64], [40.5, 64], [40.5, 33], [44, 33], [44, 24], [46.5, 24]]), "colours": "any", "pivot": [42 + OFF[0], 60], "parent": "body", "z": 4},
            {"name": "cape", "poly": sh([[1, 37], [21, 37], [21, 59], [1, 59]]), "colours": "any", "pivot": [22 + OFF[0], 44], "parent": "body", "z": 0},
            {"name": "body", "poly": None, "pivot": [30 + OFF[0], 60], "parent": None, "z": 1},
        ],
        "frames": frames,
    }


def fr(body: float, bdx: float, slab: tuple[float, float, float], head: float, cape: float) -> dict:
    return {"body": {"rot": body, "dx": bdx}, "slab": {"dx": slab[0], "dy": slab[1], "rot": slab[2]}, "head": {"rot": head}, "cape": {"rot": cape}}


TELL = [fr(0, 0, (0, -1, 0), 0, 0), fr(-3, -1, (-2, -2, -3), -2, 3), fr(-7, -2, (-4, -4, -6), -5, 6), fr(-11, -3, (-6, -6, -9), -9, 9), fr(-12, -3, (-7, -7, -11), -10, 10), fr(-10, -3, (-5, -5, -8), -8, 8)]
STRIKE = [fr(4, 2, (6, -2, 2), 3, -3), fr(8, 4, (11, 0, 4), 6, -6), fr(9, 5, (13, 1, 5), 7, -7)]
RECOVER = [fr(9, 5, (12, 1, 4), 7, -6), fr(6, 3, (8, 3, 2), 11, -4), fr(3, 1, (5, 2, 1), 7, -2), fr(-2, 0, (2, 0, 0), 2, 2), fr(0, 0, (1, 0, 0), 0, 0)]
HOLDS = {"shove_tell": [6, 6, 6, 8, 6, 4], "shove_strike": [2, 3, 3], "shove_recover": [10, 8, 8, 9, 9]}


def main() -> None:
    write = "--write" in sys.argv
    src = ck.source_png(SHEET, (64, 64), 0, 0, CELL, OFF, WORK / "src_idle_pad.png")
    import numpy as np
    ck.use_source_colours(src)
    ys = np.where(np.array(Image.open(src).convert("RGBA"))[..., 3] > 0)[0]
    ground = int(ys.max())
    frames = TELL + STRIKE + RECOVER
    rel = str(src.relative_to(ROOT)).replace("\\", "/")
    baked = ck.bake(rig(rel, ground, frames), WORK / "bake")
    # the slab alone (every other pixel cleared) baked with the same curves: the smear is made from its silhouette
    from PIL import ImageDraw
    srcim = Image.open(src).convert("RGBA")
    mask = Image.new("L", srcim.size, 0)
    ImageDraw.Draw(mask).polygon([(x, y) for x, y in sh([[46.5, 8], [62, 8], [62, 64], [40.5, 64], [40.5, 33], [44, 33], [44, 24], [46.5, 24]])], fill=255)
    only = Image.new("RGBA", srcim.size, (0, 0, 0, 0))
    only.paste(srcim, (0, 0), mask)
    only_path = WORK / "src_slab_only.png"
    only.save(only_path)
    slab_baked = ck.bake(rig(str(only_path.relative_to(ROOT)).replace("\\", "/"), ground, frames), WORK / "bake_slab")
    out: dict[str, list[Image.Image]] = {"shove_tell": [], "shove_strike": [], "shove_recover": []}
    names = ["shove_tell"] * len(TELL) + ["shove_strike"] * len(STRIKE) + ["shove_recover"] * len(RECOVER)
    for i, (nm, im) in enumerate(zip(names, baked)):
        f = ck.Frame(im)
        sdx, sdy = int(frames[i]["slab"]["dx"]), int(frames[i]["slab"]["dy"])
        body_dx = int(frames[i]["body"]["dx"])
        # the slab's seams go crimson as the tell builds (the brightest ice pixels in the slab's box), stay crimson through the strike
        glow = {"shove_tell": [0.0, 0.0, 0.35, 0.8, 1.0, 1.0], "shove_strike": [1.0, 1.0, 0.6], "shove_recover": [0.3, 0.0, 0.0, 0.0, 0.0]}[nm][len(out[nm])]
        if glow > 0:
            box = (40 + OFF[0] + sdx + body_dx, 8 + sdy - 2, 64 + OFF[0] + sdx + body_dx + 2, 64)
            cnt = 0
            def to_red(r: int, g: int, b: int, glow=glow) -> tuple[int, int, int] | None:
                nonlocal cnt
                lum = r + g + b
                if lum > 560:
                    cnt += 1
                    return RED if (cnt % 100) < glow * 100 else None
                if lum > 430 and glow > 0.7:
                    return RED_MID
                return None
            f.recolour(box, to_red)
        idx = len(out[nm])
        if nm == "shove_strike" and idx in (0, 1):  # the smear: crescents of ice chips trailing the slab's back edge (they bow backward at the ends, thin out and stay solid pixels)
            sl = slab_baked[i].load()
            ys_s = [y for y in range(CELL[1]) if any(sl[x, y][3] > 0 for x in range(CELL[0]))]
            ytop, ybot = min(ys_s), max(ys_s)
            for gi, g in enumerate([4, 9, 14] if idx == 1 else [4, 8]):
                for y in range(ytop + 2, ybot - 1, 2):
                    row = [x for x in range(CELL[0]) if sl[x, y][3] > 0]
                    if not row:
                        continue
                    t = (y - (ytop + ybot) / 2.0) / ((ybot - ytop) / 2.0)
                    bow = int(round(5 * t * t)) + g
                    keep = (y // 2 + gi) % (2 if gi == 0 else 3) != 0
                    if keep:
                        ln = 3 if gi == 0 else 2
                        for k in range(ln):
                            f.put(min(row) - bow - k, y, ICE_HI if (gi + y // 2) % 2 == 0 else ICE, under=True)
        if nm == "shove_strike" and idx == 2:  # contact: ice chips fly off the slab's face
            fx = 62 + OFF[0] + sdx + body_dx
            for (dx, dy) in [(2, 12), (4, 9), (3, 17), (6, 14), (5, 22), (8, 19), (3, 28), (7, 31), (4, 36), (9, 26)]:
                f.rect(fx + dx, 8 + sdy + dy, 2 if (dx + dy) % 3 else 1, 2 if dx % 2 else 1, ICE_HI if dx % 2 else ICE)
        # the arm: his hands are behind the slab; when it stands off the body, draw the forearm that holds it (a 3 px sleeve in the cloak's own colour, ink above and below)
        sl2 = slab_baked[i].load()
        mp = f.im.load()
        xl = min([x for y in range(34, 50) for x in range(CELL[0]) if sl2[x, y][3] > 0] or [999])
        bx = [x for y in range(36, 46) for x in range(0, xl) if mp[x, y][3] > 0 and sl2[x, y][3] == 0]
        if xl < 999 and bx and xl - max(bx) > 1:
            xb = max(bx)
            sleeve = (0x3b, 0x41, 0x60)  # the cloak's own dark fill; a lighter row on top where the light falls
            dyl = 41 + (int(frames[i]["slab"]["dy"]) // 2)
            for xx in range(xb - 1, xl + 1):
                yy = 41 + round((dyl - 41) * (xx - xb) / max(1, xl - xb))
                for oy in (-2, 2):
                    f.put(xx, yy + oy, ck.INK)
                for oy in (-1, 0, 1):
                    f.put(xx, yy + oy, (0x5a, 0x62, 0x86) if oy == -1 else sleeve)
            f.rect(xl - 1, dyl - 1, 2, 3, (0xb5, 0xb4, 0xd0))  # the hand on the slab's edge
        out[nm].append(f.done())
    import numpy as _np
    for i, sb in enumerate(slab_baked):
        a = _np.array(sb)[..., 3] > 0
        xs = _np.where(a.any(axis=0))[0]
        ys2 = _np.where(a.any(axis=1))[0]
        print("slab frame", i, names[i], "front x from the feet", int(xs.max()) - ANCHOR[0], "top y", int(ys2.min()), "bottom y", int(ys2.max()))
    ck.contact_sheet(out, PROOF / "pilgrim_r45_3x.png", PROOF / "pilgrim_r45_sil_3x.png", holds=HOLDS)
    ck.animatic_gif([(out["shove_tell"], HOLDS["shove_tell"]), (out["shove_strike"], HOLDS["shove_strike"]), (out["shove_recover"], HOLDS["shove_recover"])], PROOF / "pilgrim_r45_animatic.gif")
    for nm, frs in out.items():
        print(nm, len(frs), "min neighbour diff %", round(min(ck.diff_pct(frs[i], frs[i + 1]) for i in range(len(frs) - 1)), 1))
    if write:
        entry = ck.write_extra_sheet(ROOT / "assets/enemies/snow/pilgrim/pilgrim_r45.png", out, CELL, ANCHOR, {k: {"holds": v, "fps": 10, "loop": False} for k, v in HOLDS.items()})
        ck.merge_extra(SHEET_JSON, entry)
        print("wrote the extra sheet and the clip table")


if __name__ == "__main__":
    main()
