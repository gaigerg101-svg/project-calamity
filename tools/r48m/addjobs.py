"""Run 48 M: record pinned pixminimax jobs by drawing NAME. python tools/r48m/addjobs.py <take> <job> <first_name> <last_name> <seed> "<what>" [...6 per job]"""
import json, sys
from pathlib import Path
p = Path(__file__).parent / "jobs.json"
j = json.loads(p.read_text(encoding="utf-8"))
a = sys.argv[1:]
for i in range(0, len(a), 6):
    t, job, fa, fb, seed, what = a[i:i + 6]
    j[t] = {"job": job, "frames": 8, "tool": "animate_image_pixminimax", "first": -1, "last": -1, "first_name": fa, "last_name": fb, "seed": int(seed), "what": what}
p.write_bytes((json.dumps(j, indent=1) + "\n").encode("utf-8"))
print(len(j), "jobs")
