"""Run 45 lane M: the Prayer Bell's toll from the PixelLab skeleton take (13 frames of the bell swinging in its fixed frame: proofs/r45/m/work/bell/pl_a, explicit skeletons from tools/r45m/rigs/bell_kp.py):
5 drawings of the wind-up (its bronze bands go crimson as it builds), 3 of the toll (shock crescents leave both sides of the mouth, the same solid chips as the rig version), 5 of the settle.
python tools/r45m/rigs/bell_pl.py [--write]
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bell as bl  # noqa: E402
import clipkit as ck  # noqa: E402
from PIL import Image  # noqa: E402

ROOT = ck.ROOT
SRC = ROOT / "proofs/r45/m/work/bell/pl_a"
CELL = (96, 80)
ANCHOR = (48, 74)
HOLDS = {"toll_tell": [8, 7, 7, 7, 7], "toll_strike": [3, 3, 2], "toll_settle": [6, 6, 6, 6, 6]}
META = {k: {"holds": v, "fps": 10, "loop": False} for k, v in HOLDS.items()}
GLOW = [0.15, 0.3, 0.5, 0.7, 0.85]
KP_IDX = [1, 2, 3, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14]  # the take's 13 drawings = these frames of the 15 posed skeletons (proofs/r45/m/work/bell/kp.json)


def box_of(i: int) -> tuple[int, int, int, int]:
    """The recolour box follows the bell (its body is about 28 px wide): never the iron frame's own rust, which would read as a dotted crimson line."""
    kp = json.loads((ROOT / "proofs/r45/m/work/bell/kp.json").read_text(encoding="utf-8"))[KP_IDX[i]]
    d = {k["label"]: k for k in kp}
    cx = round(d["bell_mid"]["x"] * 96.0) + 1
    return (cx - 12, 24, cx + 12, 66)


def main() -> None:
    write = "--write" in sys.argv
    ck.use_source_colours(ROOT / "proofs/r45/m/work/bell/bell_src.png")
    raw = [Image.open(SRC / f"f_{i:02d}.png").convert("RGBA") for i in range(13)]
    plan = [("toll_tell", i, GLOW[i], 0) for i in range(5)] + [("toll_strike", 5 + k, 1.0, k + 1) for k in range(3)] + [("toll_settle", 8 + k, 0.0, 0) for k in range(5)]
    out: dict[str, list[Image.Image]] = {"toll_tell": [], "toll_strike": [], "toll_settle": []}
    for nm, i, g, ring in plan:
        f = ck.Frame(ck.snap(raw[i]))
        if g > 0:  # the bell's bronze bands: only horizontal runs of 3+ rust pixels inside the bell's box (the frame's own rust dots are 1-2 px: never recoloured)
            x0, y0, x1, y1 = box_of(i)
            cnt = 0
            for y in range(y0, y1):
                x = x0
                while x < x1:
                    def cand(xx: int, yy: int = y) -> bool:
                        p = f.px[xx, yy]
                        return p[3] > 0 and p[0] > p[1] + 18 and p[0] > 110
                    if cand(x):
                        e = x
                        while e < x1 and cand(e):
                            e += 1
                        if e - x >= 3:
                            for xx in range(x, e):
                                p = f.px[xx, y]
                                cnt += 1
                                lum = p[0] + p[1]
                                col = bl.RED if lum > 300 else (bl.CRIMSON if lum > 200 else bl.RED_DK)
                                if (cnt % 100) < g * 100:
                                    f.px[xx, y] = (col[0], col[1], col[2], 255)
                        x = e
                    else:
                        x += 1
        if ring:
            for side in (-1, 1):
                cx = 49 + side * 15
                a0, a1 = (-30, 75) if side > 0 else (105, 210)
                if ring == 1:
                    bl.arc(f, cx, 61, 6, a0, a1, [bl.WHITE_HOT, bl.HOT], thick=2)
                elif ring == 2:
                    bl.arc(f, cx, 61, 6, a0, a1, [bl.HOT, bl.RED_DK], thick=1)
                    bl.arc(f, cx, 61, 11, a0 + 6, a1 - 6, [bl.ICE_HI, bl.ICE], thick=2)
                else:
                    bl.arc(f, cx, 61, 11, a0 + 6, a1 - 6, [bl.ICE], thick=1, breaks=2)
                    bl.arc(f, cx, 61, 16, a0 + 14, a1 - 14, [bl.ICE_HI, bl.ICE], thick=2, breaks=3)
        out[nm].append(f.done())
    pg = ROOT / "proofs/r45/m/bell"
    ck.contact_sheet(out, pg / "bell_r45_3x.png", pg / "bell_r45_sil_3x.png", holds=HOLDS)
    for nm, frs in out.items():
        print(nm, len(frs), "min neighbour diff %", round(min(ck.diff_pct(frs[i], frs[i + 1]) for i in range(len(frs) - 1)), 2))
    if write:
        entry = ck.write_extra_sheet(ROOT / "assets/enemies/snow/bell/bell_r45.png", out, CELL, ANCHOR, META)
        ck.merge_extra(ROOT / "assets/enemies/snow/bell/bell.json", entry)
        print("wrote the PixelLab extra sheet")


if __name__ == "__main__":
    main()
