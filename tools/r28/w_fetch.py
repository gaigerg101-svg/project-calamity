"""Run 28 lane W: fetch finished PixelLab images by job id into art/wip/r28w/gen/<name>.png (retries while the job is still running).
  python tools/r28/w_fetch.py <name>=<job_id>[:<count>] ...     a count fetches candidates 0..count-1 as <name>_<i>.png
"""
import sys, time, urllib.request
from pathlib import Path
OUT = Path(__file__).resolve().parents[2] / "art" / "wip" / "r28w" / "gen"
OUT.mkdir(parents=True, exist_ok=True)


def get(url: str, dest: Path) -> bool:
    for t in range(40):
        try:
            with urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": "calamity-tools"}), timeout=60) as r:
                dest.write_bytes(r.read())
            return True
        except Exception:  # 423 while running
            time.sleep(6)
    return False


for a in sys.argv[1:]:
    name, jid = a.split("=", 1)
    n = 0
    if ":" in jid:
        jid, cnt = jid.split(":")
        n = int(cnt)
    base = f"https://api.pixellab.ai/mcp/images/{jid}/download"
    if n == 0:
        print("OK" if get(base, OUT / f"{name}.png") else "FAIL", name)
    else:
        for i in range(n):
            print("OK" if get(f"{base}?index={i}", OUT / f"{name}_{i}.png") else "FAIL", f"{name}_{i}")
