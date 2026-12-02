"""Run 48 M item 2: per staged jump, the step X -> Y before and X -> M -> Y after: the meter's % (texture + pose) and the silhouette change (1 - IoU at the
best +-4 px shift: the pose part). python tools/r48m/fixtable.py  (reads tools/r48m/jobs.json + every seg.json's r48_inserts; the built extension)"""
import json, sys
from pathlib import Path
import numpy as np
ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/r47f")); sys.path.insert(0, str(ROOT / "tools/r46"))
import fluid_meter as fm  # noqa: E402
from clip_check import Sheets  # noqa: E402


def sil(a, b):
    ma, mb = fm._mask(a), fm._mask(b)
    h, w = ma.shape
    best = 1.0
    for dy in range(-4, 5):
        for dx in range(-4, 5):
            s = np.zeros_like(mb)
            s[max(0, dy):min(h, h + dy), max(0, dx):min(w, w + dx)] = mb[max(0, -dy):min(h, h - dy), max(0, -dx):min(w, w - dx)]
            u = (ma | s).sum()
            best = min(best, 1 - (ma & s).sum() / u if u else 0)
    return best


sh = Sheets(ROOT / "assets/bosses/desire_r47")
jobs = json.loads((Path(__file__).parent / "jobs.json").read_text(encoding="utf-8"))
print("| jump (clip) | X -> Y before: meter % / pose | X -> M | M -> Y |")
print("|---|---|---|---|")
for sd in sorted((ROOT / "assets/bosses/desire_r47/src").glob("*/*/seg.json")):
    m = json.loads(sd.read_text(encoding="utf-8"))
    if m["id"].startswith("cl_kh") and m["id"].endswith("s") or m["id"] == "cl_rc164_sh":
        continue  # clones
    repicked = {int(r["new"]) for r in m.get("r48_repicks", [])}
    for ins in m.get("r48_inserts", []):
        if int(ins["new"]) in repicked:
            continue  # re-drawn later by a hop re-pick (tools/r48m/hoppick.py): the pinned pair no longer describes it
        mname = f"r47_{m['id']}_{ins['new']}"
        if mname not in sh.names:
            continue
        mi = sh.names.index(mname)
        jb = jobs.get(ins["take"], {})
        if jb.get("first_name") and jb.get("last_name"):  # the pair the call was pinned on (a later insert may sit between them now)
            x, y = sh.names.index(jb["first_name"]), sh.names.index(jb["last_name"])
        else:
            seq = m["sequence"]
            k = next(i for i, e in enumerate(seq) if e.get("new") == ins["new"])
            def idx(e):
                return int(e["ref"]) if "ref" in e else sh.names.index(f"r47_{m['id']}_{e['new']}")
            x, y = idx(seq[k - 1]), idx(seq[k + 1])
        cx, cm, cy = sh.cell(x), sh.cell(mi), sh.cell(y)
        print(f"| {sh.names[x]} -> {sh.names[y]} ({m['clip']}) | {fm._diff(cx, cy):.0f} % / {sil(cx, cy):.2f} | {fm._diff(cx, cm):.0f} % / {sil(cx, cm):.2f} | {fm._diff(cm, cy):.0f} % / {sil(cm, cy):.2f} |")
