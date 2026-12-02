"""Run 63 lead (from tools/r62/walkread.py): Run 62 lead (from tools/r61/walkread.py): read one walk's log (result, ASSISTs, R57/R58/R59/R60/R61/R62 notes, hooks, worst frames) and build a sheet of its stills.
Usage: lead_walkread.py <walk dir> [<out sheet> [<from still> <to still> [cols]]]"""
import json, sys
from pathlib import Path
from PIL import Image, ImageDraw
d = Path(sys.argv[1])
j = json.loads((d / "walk_log.json").read_text(encoding="utf-8"))
tl = j.get("timeline", [])
a = [e for e in tl if "ASSIST" in str(e.get("what", ""))]
print(j.get("result"), j.get("seconds"), "fails", j.get("fails"), "overlaps", j.get("overlaps"), "ASSISTs", len(a), [x.get("t") for x in a])
print("  notes", [(e.get("t"), str(e.get("what"))[9:48]) for e in tl if "R57 NOTE" in str(e.get("what", "")) or "R58 NOTE" in str(e.get("what", "")) or "R59 NOTE" in str(e.get("what", "")) or "R60 NOTE" in str(e.get("what", "")) or "R61 NOTE" in str(e.get("what", "")) or "R62 NOTE" in str(e.get("what", "")) or "R63 NOTE" in str(e.get("what", ""))])
print("  hooks", [(e.get("t"), str(e.get("what"))[5:40]) for e in tl if str(e.get("what", "")).startswith("hook ")])
perf = j.get("perf_uncapped_incl_captures", {}) or {}
top = sorted(perf.items(), key=lambda kv: -float(kv[1].get("max_ms", 0)))[:6]
print("  worst frames", [(c, round(float(p.get("max_ms", 0))), "p95", round(float(p.get("p95_ms", 0))), p.get("frames")) for c, p in top])
if len(sys.argv) > 2:
    lo = int(sys.argv[3]) if len(sys.argv) > 3 else 0
    hi = int(sys.argv[4]) if len(sys.argv) > 4 else 10 ** 9
    cols = int(sys.argv[5]) if len(sys.argv) > 5 else 3
    names = sorted(n for n in (d / "stills").glob("*.jpg") if len(n.name.split("_")[0]) == 4 and lo <= int(n.name[:4]) <= hi)
    tw, th = (640, 360) if cols <= 3 else (480, 270)
    rows = (len(names) + cols - 1) // cols
    sheet = Image.new("RGB", (cols * tw, rows * (th + 14)), (18, 18, 26))
    dr = ImageDraw.Draw(sheet)
    for i, n in enumerate(names):
        im = Image.open(n).convert("RGB")
        if im.size != (tw, th):
            im = im.resize((tw, th), Image.LANCZOS)
        x, y = (i % cols) * tw, (i // cols) * (th + 14)
        sheet.paste(im, (x, y + 14)); dr.text((x + 3, y + 1), n.name[:-4], fill=(230, 230, 160))
    sheet.save(sys.argv[2]); print("  sheet", sys.argv[2], sheet.size, len(names), "stills")
