#!/usr/bin/env python3
"""Run 17 lane B: a pop detector. For every drawing change inside a clip, and at every hand-off between the clips of a move (idle -> wind-up
-> strike -> recovery -> idle), the overlap of the two silhouettes (alpha masks in the cell, placed as the game places them: IoU) and the
change of their box. A low IoU is a pop (a jump the eye cannot follow).  python -I tools/r17b/pop_check.py [threshold]"""
import json
import sys
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
D = ROOT / "assets" / "bosses" / "desire_r15"
meta = json.loads((D / "desire.json").read_text())
sheet = Image.open(D / "desire.png").convert("RGBA")
cw, ch = meta["cell"]
cols = meta["atlas_cols"]
names = meta["frame_names"]
A = meta["animations"]
TH = float(sys.argv[1]) if len(sys.argv) > 1 else 0.35
# --sheet true: the true form's sheet; --clips a,b,c: these clips each on its own (every drawing change inside it, the loop's wrap too)
if "--sheet" in sys.argv and sys.argv[sys.argv.index("--sheet") + 1] == "true":
    D = ROOT / "assets" / "bosses" / "desire_true"
    meta = json.loads((D / "desire.json").read_text())
    sheet = Image.open(D / "desire.png").convert("RGBA")
    cw, ch = meta["cell"]
    cols = meta["atlas_cols"]
    names = meta["frame_names"]
    A = meta["animations"]
ONLY = sys.argv[sys.argv.index("--clips") + 1].split(",") if "--clips" in sys.argv else None
_m: dict = {}


def mask(f: int) -> set:
    if f not in _m:
        c = sheet.crop(((f % cols) * cw, (f // cols) * ch, (f % cols) * cw + cw, (f // cols) * ch + ch))
        a = c.getchannel("A").point(lambda v: 255 if v else 0).resize((cw // 2, ch // 2), Image.NEAREST)  # half size: tolerant of 1 px
        _m[f] = {i for i, v in enumerate(a.getdata()) if v}
    return _m[f]


def iou(a: int, b: int) -> float:
    ma, mb = mask(a), mask(b)
    return len(ma & mb) / max(1, len(ma | mb))


MOVES = [["idle", "lunge_windup", "lunge_strike", "lunge_recover", "idle"], ["idle", "rake_windup", "rake_strike", "rake_recover", "idle"],
         ["idle", "grasp_windup", "grasp_strike", "grasp_recover", "idle"], ["idle", "volley_windup", "volley_strike", "volley_recover", "idle"],
         ["idle", "last_gift_windup", "lunge_strike", "lunge_recover", "idle"],
         ["idle", "stoop_windup", "stoop_strike", "stoop_recover", "idle"], ["idle", "scythe_windup", "scythe_strike", "scythe_recover", "idle"],
         ["idle", "rain_windup", "rain_strike", "rain_recover", "idle"], ["idle", "shards_windup", "shards_strike", "shards_recover", "idle"],
         ["idle", "lance_windup", "lance_strike", "lance_recover", "idle"], ["idle", "hurt", "idle"], ["idle", "turn"], ["idle", "stalk", "idle"],
         ["fall_idle"]]
if ONLY is not None:
    MOVES = [[c] for c in (ONLY if ONLY != ["all"] else list(A.keys()))]
bad = []
for mv in MOVES:
    seq = []
    for k, clip in enumerate(mv):
        t = A[clip]["tick_to_frame"]
        if k == 0 and clip == "idle" and len(mv) > 1:
            t = t[-1:]  # the idle hands off from its last drawing
        elif k == len(mv) - 1 and clip == "idle":
            t = t[:1]
        seq += [(clip, i, f) for i, f in enumerate(t)]
        if len(mv) == 1 and A[clip].get("loop"):
            seq.append((clip, len(t), t[0]))  # the loop's wrap
    for (c0, i0, f0), (c1, i1, f1) in zip(seq, seq[1:]):
        if f0 == f1:
            continue
        v = iou(f0, f1)
        if v < TH:
            bad.append((v, f"{c0}[{i0}] {names[f0]} -> {c1}[{i1}] {names[f1]}"))
for v, s in sorted(set(bad)):
    print(f"{v:.2f}  {s}")
print(len(set(bad)), "changes under", TH)
