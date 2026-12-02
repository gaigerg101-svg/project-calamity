"""Run 47 lane M: meter every idle (ext / breath loop) segment as --kind=idle at its own ticks. python tools/r47m/extcheck.py [fall|cloister]"""
import json, subprocess, sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).parent))
ph = sys.argv[1] if len(sys.argv) > 1 else "fall"
sys.argv = ["x", "--phase=" + ph]
import clipcheck as cc
rows = []
for sd in sorted(cc.SRC.iterdir()):
    if not (sd / "seg.json").exists():
        continue
    m = json.loads((sd / "seg.json").read_text())
    if m.get("kind") != "idle":
        continue
    ent = cc.seg_entries(sd)
    cells, holds = [e[0] for e in ent], [e[2] for e in ent]
    png = cc.OUTD / f"ext_{sd.name}.png"
    cc.strip(cells, png)
    ln = cc.meter(png, holds, "idle", sd.name)
    print(sd.name, "ticks", sum(holds), ln.replace("|", " ").strip()[:170])
