"""python tools/r47m/addjob.py <take> <job_id> <frames> <first> <last> <seed> "<what>" [phase]   -> tools/r47m/jobs.json"""
import json, sys
from pathlib import Path
p = Path(__file__).parent / "jobs.json"
j = json.loads(p.read_text())
t, job, fr, a, b, seed, what = sys.argv[1:8]
j[t] = {"job": job, "frames": int(fr), "tool": "animate_image_pixminimax", "phase": sys.argv[8] if len(sys.argv) > 8 else "fall", "first": int(a), "last": int(b), "seed": int(seed), "what": what}
p.write_text(json.dumps(j, indent=1))
