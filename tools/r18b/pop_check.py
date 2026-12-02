#!/usr/bin/env python3
"""Run 18 lane B: Run 17's pop detector (tools/r17b/pop_check.py) on the tall form's moves, plus a PALETTE pop check: at every drawing change
the share of pixels whose colour is in neither drawing's top ramp (a colour that appears or vanishes in one step). Prints the worst.
  python -I tools/r18b/pop_check.py [iou_threshold] [palette_threshold]"""
import json
import sys
from collections import Counter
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
PTH = float(sys.argv[2]) if len(sys.argv) > 2 else 0.12
_m: dict = {}
_c: dict = {}


def cell(f: int) -> Image.Image:
    return sheet.crop(((f % cols) * cw, (f // cols) * ch, (f % cols) * cw + cw, (f // cols) * ch + ch))


def mask(f: int) -> set:
    if f not in _m:
        a = cell(f).getchannel("A").point(lambda v: 255 if v else 0).resize((cw // 2, ch // 2), Image.NEAREST)
        _m[f] = {i for i, v in enumerate(a.get_flattened_data()) if v}
    return _m[f]


def colours(f: int) -> Counter:
    if f not in _c:
        _c[f] = Counter(p[:3] for p in cell(f).get_flattened_data() if p[3])
    return _c[f]


def iou(a: int, b: int) -> float:
    ma, mb = mask(a), mask(b)
    return len(ma & mb) / max(1, len(ma | mb))


def pal_pop(a: int, b: int) -> float:
    ca, cb = colours(a), colours(b)
    na, nb = sum(ca.values()), sum(cb.values())
    new = sum(v for k, v in cb.items() if ca.get(k, 0) < 0.02 * na and v > 0.02 * nb)
    return new / max(1, nb)


I = "p1_idle"
MOVES = [[I, "p1_cast_a", "p1_cast_a_release", "p1_cast_recover", I], [I, "p1_cast_b", "p1_cast_b_release", "p1_cast_recover", I],
         [I, "p1_cast_c", "p1_cast_c_release", "p1_cast_recover", I], [I, "p1_cast_c", "p1_cast_c_hold"],
         [I, "p1_lunge_windup", "p1_lunge", "p1_lunge_recover", I], [I, "p1_hurt", I], [I, "p1_blink_out"], ["p1_blink_in", I],
         [I, "p1_stagger", I], [I, "p1_drift", I], [I], ["p1_drift"]] + ([["p1_transform"]] if "p1_transform" in A else [])
bad = []
pal = []
for mv in MOVES:
    seq = []
    for k, clip in enumerate(mv):
        t = A[clip]["tick_to_frame"]
        if k == 0 and clip == I and len(mv) > 1:
            t = t[-1:]
        elif k == len(mv) - 1 and clip == I and len(mv) > 1:
            t = t[:1]
        seq += [(clip, i, f) for i, f in enumerate(t)]
        if len(mv) == 1 and A[clip].get("loop"):
            seq.append((clip, len(t), t[0]))
    for (c0, i0, f0), (c1, i1, f1) in zip(seq, seq[1:]):
        if f0 == f1:
            continue
        v = iou(f0, f1)
        if v < TH:
            bad.append((v, f"{c0}[{i0}] {names[f0]} -> {c1}[{i1}] {names[f1]}"))
        p = pal_pop(f0, f1)
        if p > PTH:
            pal.append((p, f"{c0}[{i0}] {names[f0]} -> {c1}[{i1}] {names[f1]}"))
for v, s in sorted(set(bad)):
    print(f"shape {v:.2f}  {s}")
for v, s in sorted(set(pal), reverse=True):
    print(f"palette {v:.2f}  {s}")
print(len(set(bad)), "shape changes under", TH, "|", len(set(pal)), "palette changes over", PTH)
