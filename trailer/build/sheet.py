"""Run 64 TR: a 3x3 contact sheet of a take (9 frames, evenly spaced, or the frames given), each at 1x (640x360) or --half.
python trailer/build/sheet.py <take.mkv> <out.png> [--half] [--frames=a,b,c,...] [--from=f0 --to=f1]"""
import subprocess, sys
from pathlib import Path
take, out = sys.argv[1], sys.argv[2]
opts = {a.split("=")[0]: a.split("=")[1] for a in sys.argv[3:] if "=" in a}
n = int(subprocess.run(["ffprobe", "-v", "error", "-count_packets", "-select_streams", "v:0", "-show_entries", "stream=nb_read_packets",
                        "-of", "csv=p=0", take], capture_output=True, text=True).stdout.strip() or "0")
if "--frames" in opts:
    fr = [int(x) for x in opts["--frames"].split(",")]
else:
    a, b = int(opts.get("--from", 0)), int(opts.get("--to", n - 1))
    fr = [a + (b - a) * i // 8 for i in range(9)]
sel = "+".join(r"eq(n\,%d)" % f for f in fr)
sc = ",scale=320:180:flags=neighbor" if "--half" in sys.argv else ""
k = len(fr)
cols = 3
rows = (k + cols - 1) // cols
vf = "select='%s'%s,tile=%dx%d" % (sel, sc, cols, rows)
subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", take, "-vf", vf, "-fps_mode", "passthrough", "-frames:v", "1", out], check=True)
print("%s: %d frames; sheet of %s -> %s" % (Path(take).name, n, fr, out))
