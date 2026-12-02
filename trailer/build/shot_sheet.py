"""Run 64 TR: one frame per shot (its middle frame) at 1x from the native timeline (captures/cut_v3/joined_native.mkv), 6 across.
python trailer/build/shot_sheet.py <shots json> <out.png> [--half]"""
import json, subprocess, sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).parent))
ROOT = Path(__file__).resolve().parents[2]
data = json.loads(Path(sys.argv[1]).read_text(encoding="utf-8-sig"))
import cut_v3 as C
mids = []
for s in data["shots"]:
    a, b = C.frame(C.T[s["from"]]), C.frame(C.T[s["to"]])
    mids.append((a + b) // 2)
sel = "+".join(r"eq(n\,%d)" % m for m in mids)
rows = (len(mids) + 5) // 6
sc = ",scale=320:180:flags=neighbor" if "--half" in sys.argv else ""
subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", str(ROOT / "captures" / "cut_v3" / "joined_native.mkv"), "-vf",
                "select='%s'%s,tile=6x%d" % (sel, sc, rows), "-fps_mode", "passthrough", "-frames:v", "1", sys.argv[2]], check=True)
print("%d shots -> %s (6 x %d, row by row in time order)" % (len(mids), sys.argv[2], rows))
