"""Run 52 lane E: wait (bounded, 170 s) for the next 'batch' line or SWEEP DONE in the sweep's output file; print the batch lines.  python tools/r52e/wait_batch.py <output file>"""
import sys
import time

p = sys.argv[1]
t0 = time.time()
n0 = open(p, errors="ignore").read().count("batch")
s = ""
while time.time() - t0 < 170:
    s = open(p, errors="ignore").read()
    if "SWEEP DONE" in s or s.count("batch") > n0:
        break
    time.sleep(5)
print("\n".join(ln for ln in s.splitlines() if ln.startswith("batch") or "DONE" in ln))
