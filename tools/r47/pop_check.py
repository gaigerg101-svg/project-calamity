"""Run 47 lane A: POPS in what the game really showed. From a census log, the sequence of distinct drawings in time order (inside one finale stage), every neighbouring
pair judged by the meter's pop rules (tools/r46/fluid_meter.py: the share of dark pixels on the silhouette edge jumps by > 0.22, or the opaque area changes by > 30 %).
Reports pops per 100 drawing changes and the worst pairs, for any log (rows ON or the Run 37 baseline); a pair is attributed to its two play ids.
  python tools/r47/pop_check.py <log.jsonl> [--stage=chamber] [--ext=proofs/r47/a/ext_build]"""
import json
import sys
from collections import Counter
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[2]
for p in ("tools/r47", "tools/r46", "tools/r47lead"):
    sys.path.insert(0, str(ROOT / p))
import clip_compare as CC  # noqa: E402
import fluid_meter as FM  # noqa: E402

args = [a for a in sys.argv[1:] if not a.startswith("--")]
o = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
stage = o.get("stage", "chamber")
at = CC.Atlas2(Path(o.get("ext", str(ROOT / "proofs/r47/a/ext_build"))))
at_names = list(at.m15["frame_names"]) + list(at.ext["frame_names"])
rows = []
for ln in Path(args[0]).read_text(encoding="utf-8").splitlines():
    if ln.startswith("{"):
        d = json.loads(ln)
        if d.get("st") == stage:
            rows.append((int(d["t"]), str(d["id"]), int(d["i"])))
rows.sort()
seq: list[tuple[int, str]] = []
for t, pid, i in rows:
    if not seq or seq[-1][0] != i:
        seq.append((i, pid))
memo: dict[int, tuple[float, int]] = {}


def feat(i: int) -> tuple[float, int]:
    if i not in memo:
        c = at.cell(i)
        memo[i] = (FM._edge_dark(c), int((c[..., 3] > 0).sum()))
    return memo[i]


pops = Counter()
pairs = Counter()
n = 0
for (a, ida), (b, idb) in zip(seq, seq[1:]):
    if ida != idb and ({"p1_blink_out", "p1_blink_in"} & {ida, idb}):
        continue  # the blink dissolves on purpose
    ea, aa = feat(a)
    eb, ab = feat(b)
    n += 1
    why = []
    if abs(ea - eb) > FM.OUTLINE_JUMP:
        why.append("outline")
    if aa and abs(ab - aa) / max(aa, ab) > FM.AREA_JUMP and min(aa, ab) > 400:
        why.append("area")
    if why:
        pops[(ida, idb)] += 1
        pairs[(a, b)] += 1
tot = sum(pops.values())
print(f"{stage}: {n} drawing changes, {tot} pops ({100 * tot / max(n, 1):.1f} per 100)")
for (ida, idb), k in pops.most_common(10):
    print(f"  {ida:22s} -> {idb:22s} x{k}")
if "pairs" in o:
    for (a, b), k in pairs.most_common(12):
        print(f"  #{a} -> #{b} x{k}  edge-dark {feat(a)[0]:.2f} -> {feat(b)[0]:.2f}  area {feat(a)[1]} -> {feat(b)[1]}  ({at_names[a] if a < len(at_names) else '?'} -> {at_names[b] if b < len(at_names) else '?'})")
