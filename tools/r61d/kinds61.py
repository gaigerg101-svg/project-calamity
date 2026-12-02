"""Run 61 D (N20: "the enemies arent really threatnening and have little animation"): the Snow kinds' attacks redrawn on their Run 52 rigs,
with parts DRAWN IN CONTEXT by PixelLab (picked by eye, docs/pixellab_log_r61_d.md), written as <kind>_r61.png/json beside the R52 sheet: an extra
sheet whose clips REPLACE the same names, loaded only with WORLD > R61 SNOW ON (R61SnowKinds.extra_for + the R61D hunks in EnemyArt).

  tortoise: snap_strike 3 drawings (4 ticks each) -> 5 (2,2,3,3,2 = the same 12 ticks): the neck shoots out 6, 16, then the DRAWN open-jaw snap
            (inpaint seed 624: the neck stretched, jaws open, a crimson mouth, icy teeth) held, then pulled 8 px back; snap_recover starts from
            the snap's reach (no pop) and draws back; snap_tell unchanged (36 ticks).
  pilgrim:  shove_strike 4 drawings (2 ticks each) -> 6 (1,1,2,1,1,2 = the same 8 ticks): the slab out in even steps, the DRAWN arm (inpaint seed
            612: a dark sleeve, a pale hand flat on the slab) on every drawing where the slab stands off the body; shove_tell 36 ticks with a
            deeper rear-back (body -13 -> -17 deg, the slab higher).
Tick totals equal the data (tell / active / recover): a test reads them (tests/r61_d_kinds_test.gd).
python tools/r61d/kinds61.py [--write] [--only=tortoise,pilgrim]"""
from __future__ import annotations

import importlib
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / "tools" / "r45m"))
sys.path.insert(0, str(ROOT / "tools" / "r52e"))
import clipkit as ck  # noqa: E402
from trim import trim_sheet  # noqa: E402

GEN = ROOT / "proofs/r61/d/gen"
WORK = ROOT / "proofs/r61/d/work"
LOOK = ROOT / "proofs/r61/d/look"
ART = ROOT / "assets/enemies_r52/snow"


def capture(mod) -> dict:
    """Runs the R52 rig's main() WITHOUT --write and returns its baked clips (the contact sheet call hands them over)."""
    got: dict = {}
    real = ck.contact_sheet

    def grab(clips, *a, **k):
        got.update(clips)
    ck.contact_sheet = grab
    argv = sys.argv
    sys.argv = [argv[0]]
    try:
        mod.main()
    finally:
        sys.argv = argv
        ck.contact_sheet = real
    return got


def opaque(im: Image.Image) -> np.ndarray:
    return np.array(im.convert("RGBA"))


def paste_region(dst: Image.Image, src: Image.Image, box: tuple[int, int, int, int], at: tuple[int, int], clear_box: tuple[int, int, int, int] | None = None) -> Image.Image:
    """src's opaque pixels in `box` placed at `at` on dst (cleared first inside clear_box in dst coordinates). Alpha stays 0 / 255."""
    out = dst.copy()
    a = np.array(out)
    if clear_box is not None:
        x0, y0, x1, y1 = clear_box
        a[max(0, y0):y1, max(0, x0):x1] = 0
    s = np.array(src.convert("RGBA").crop(box))
    h, w = s.shape[:2]
    for y in range(h):
        for x in range(w):
            if s[y, x, 3] >= 128:
                ty, tx = at[1] + y, at[0] + x
                if 0 <= ty < a.shape[0] and 0 <= tx < a.shape[1]:
                    a[ty, tx] = (s[y, x, 0], s[y, x, 1], s[y, x, 2], 255)
    return Image.fromarray(a)


# ------------------------------------------------------------------------------------------------ the tortoise
def tortoise() -> tuple[dict, tuple, tuple, dict]:
    t = importlib.import_module("tortoise52")
    t.WORK = WORK / "tortoise"
    t.PROOF = WORK / "tortoise_proof"
    fr = t.fr
    t.STRIKE = [
        fr(body=(1, 1, 0), head=(6, 0), glow=1.0, neck=6),
        fr(body=(2, 2, 0), head=(16, 0), glow=1.0, neck=16),
        fr(body=(2, 2, 0), head=(16, 0), glow=1.0, neck=16),   # 2-3: replaced by the drawn snap
        fr(body=(2, 2, 0), head=(16, 0), glow=0.95, neck=16),
        fr(body=(2, 2, 0), head=(16, 0), glow=0.9, neck=16),   # 4: the drawn snap pulled 8 px back
    ]
    t.STRIKE_H = [2, 2, 3, 3, 2]
    t.RECOVER = [
        fr(body=(2, 1, 0), head=(22, 0), glow=0.8, neck=22, dust=1),
        fr(body=(2, 1, 0), head=(16, 0), glow=0.6, neck=16),
        fr(body=(1, 1, 0), head=(11, 0), glow=0.45, neck=11),
        fr(body=(1, 0, 0), head=(7, 0), glow=0.3, neck=7),
        fr(body=(0, 0, 1), head=(4, 0), glow=0.2, neck=4),
        fr(body=(0, 0, 1), head=(1, 0), glow=0.12),
        fr(body=(0, 0, 0), head=(-1, 0), glow=0.05),
        fr(body=(0, 0, 1), head=(1, 0)),
        fr(body=(0, 0, 1), head=(1, 1)),
        fr(body=(0, 0, 0), head=(0, 0)),
    ]
    t.RECOVER_H = [12, 4, 4, 4, 4, 4, 4, 4, 4, 4]
    out = capture(t)
    snap = Image.open(GEN / "t624.png").convert("RGBA")  # 100 x 40: the R52 snap_strike drawing 2 at (0, 2), the snap drawn in the mask 50..98 x 6..30
    # canvas (cx, cy) -> CELL (cx + 22, cy + 30) (the trimmed sheet's anchor (31, 36) vs the rig's (53, 68), minus the canvas' 2 px)
    dx, dy = 22, 30
    strike = list(out["snap_strike"])
    head_box = (50, 0, 100, 40)
    for k in (2, 3):
        strike[k] = paste_region(strike[k], snap, head_box, (head_box[0] + dx, head_box[1] + dy), clear_box=(50 + dx, dy, 144, dy + 40))
    back = paste_region(strike[4], snap, (58, 0, 100, 40), (58 + dx - 8, dy), clear_box=(50 + dx, dy, 144, dy + 40))
    back = paste_region(back, snap, (50, 0, 58, 40), (50 + dx, dy))  # the neck's root stays at the shell
    strike[4] = back
    clips = {"snap_tell": out["snap_tell"], "snap_strike": strike, "snap_recover": out["snap_recover"]}
    meta = {"snap_tell": {"holds": t.TELL_H, "fps": 10, "loop": False, "raw": True},
            "snap_strike": {"holds": t.STRIKE_H, "fps": 10, "loop": False, "raw": True},
            "snap_recover": {"holds": t.RECOVER_H, "fps": 10, "loop": False, "raw": True, "loop_from": 6}}
    return clips, t.ANCHOR, (sum(t.TELL_H), sum(t.STRIKE_H), sum(t.RECOVER_H)), meta


# ------------------------------------------------------------------------------------------------ the pilgrim
def pilgrim() -> tuple[dict, tuple, tuple, dict]:
    p = importlib.import_module("pilgrim52")
    p.WORK = WORK / "pilgrim"
    p.PROOF = WORK / "pilgrim_proof"
    fr = p.fr
    p.TELL = [
        fr(body=(3, 1, 1), slab=(0, 1, 1), head=3, cape=-2),
        fr(body=(5, 1, 2), slab=(0, 2, 2), head=6, cape=-4),
        fr(body=(-4, -1, 0), slab=(-2, -3, -4), head=-3, cape=5),
        fr(body=(-9, -2, 0), slab=(-4, -6, -8), head=-7, cape=9),
        fr(body=(-14, -3, 0), slab=(-6, -8, -12), head=-11, cape=12),
        fr(body=(-16, -4, 0), slab=(-7, -9, -14), head=-12, cape=13),
        fr(body=(-17, -4, 0), slab=(-8, -10, -15), head=-13, cape=14),
    ]
    p.TELL_GLOW = [0.0, 0.0, 0.15, 0.5, 0.9, 1.0, 1.0]
    p.STRIKE = [
        fr(body=(2, 1, 0), slab=(3, -2, 1), head=2, cape=-2),
        fr(body=(4, 2, 0), slab=(6, -1, 2), head=3, cape=-3),
        fr(body=(8, 4, 0), slab=(11, 0, 4), head=6, cape=-6),
        fr(body=(9, 5, 0), slab=(13, 1, 5), head=7, cape=-7),
        fr(body=(9, 5, 0), slab=(14, 1, 5), head=7, cape=-7),
        fr(body=(9, 5, 0), slab=(14, 1, 5), head=7, cape=-7),
    ]
    p.STRIKE_H = [1, 1, 2, 1, 1, 2]
    p.STRIKE_GLOW = [1.0, 1.0, 1.0, 0.8, 0.6, 0.5]
    out = capture(p)
    arm_src = Image.open(GEN / "p612.png").convert("RGBA")  # 102 x 64: the R52 shove_strike drawing 1 with the arm drawn in the mask 44..66 x 16..44
    base = Image.open(GEN / "pilgrim_strike1_src.png").convert("RGBA")
    a = np.array(arm_src)
    b = np.array(base)
    diff = (np.abs(a[..., :3].astype(int) - b[..., :3].astype(int)).sum(-1) > 30) | ((a[..., 3] > 0) != (b[..., 3] > 0))
    part = np.zeros_like(a)
    for y in range(16, 44):
        for x in range(44, 66):
            if diff[y, x] and a[y, x, 3] > 0:
                part[y, x] = a[y, x]
    arm = Image.fromarray(part)
    dx = 10  # trimmed (102 x 64, anchor 38) -> the rig's CELL (112 x 64, anchor 48)
    strike = list(out["shove_strike"])
    # the drawn arm is placed by the slab: it was drawn on R52's drawing 1 (slab dx 11); here drawings 2.. have the slab at 11, 13, 14, 14
    shift = {2: 0, 3: 2, 4: 3, 5: 3}
    for k, s in shift.items():
        strike[k] = paste_region(strike[k], arm, (44, 16, 66, 44), (44 + dx + s, 16))
    recover = list(out["shove_recover"])
    # the drag back keeps the drawn arm while the slab stands off (R52's recover slab dx 12, 10, 7, 4): the whole arm, then only the forearm and hand
    for k, s, x0 in ((0, 1, 44), (1, -1, 44), (2, -4, 52), (3, -7, 56)):
        recover[k] = paste_region(recover[k], arm, (x0, 16, 66, 44), (x0 + dx + s, 16))
    clips = {"shove_tell": out["shove_tell"], "shove_strike": strike, "shove_recover": recover}
    meta = {"shove_tell": {"holds": p.TELL_H, "fps": 10, "loop": False, "raw": True},
            "shove_strike": {"holds": p.STRIKE_H, "fps": 10, "loop": False, "raw": True},
            "shove_recover": {"holds": p.RECOVER_H, "fps": 10, "loop": False, "raw": True, "loop_from": 6}}
    return clips, p.ANCHOR, (sum(p.TELL_H), sum(p.STRIKE_H), sum(p.RECOVER_H)), meta


def main() -> None:
    write = "--write" in sys.argv
    only = next((a.split("=", 1)[1].split(",") for a in sys.argv if a.startswith("--only=")), ["tortoise", "pilgrim"])
    LOOK.mkdir(parents=True, exist_ok=True)
    for kind in only:
        clips, anchor, ticks, meta = {"tortoise": tortoise, "pilgrim": pilgrim}[kind]()
        print(kind, {k: len(v) for k, v in clips.items()}, "ticks tell/strike/recover", ticks)
        holds = {k: m["holds"] for k, m in meta.items()}
        ck.contact_sheet(clips, LOOK / f"{kind}_r61_3x.png", None, holds=holds)
        if write:
            xclips, xcell, xanchor = trim_sheet(clips, anchor)
            entry = ck.write_extra_sheet(ART / kind / f"{kind}_r61.png", xclips, xcell, xanchor, meta)
            entry["_about"] = "Run 61 D: tools/r61d/kinds61.py (the R52 rig + parts drawn in context by PixelLab); replaces these clips by name only with WORLD > R61 SNOW ON"
            (ART / kind / f"{kind}_r61.json").write_text(json.dumps(entry, indent=1) + "\n", encoding="utf-8", newline="\n")
            print("wrote", ART / kind / f"{kind}_r61.png")


if __name__ == "__main__":
    main()
