"""Run 27 lane W: fetch finished PixelLab images by job id into art/wip/r27w/gen/<name>.png (retries while the job is still running).
  python tools/r27/w_fetch.py <name>=<job_id> ...
"""
import sys, time, urllib.request
from pathlib import Path
OUT = Path(__file__).resolve().parents[2] / "art" / "wip" / "r27w" / "gen"
OUT.mkdir(parents=True, exist_ok=True)
for a in sys.argv[1:]:
    name, jid = a.split("=", 1)
    for idx in ([None] if "#" not in name else [int(name.split("#")[1])]):
        pass
    url = f"https://api.pixellab.ai/mcp/images/{jid}/download"
    for t in range(30):
        try:
            with urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": "calamity-tools"}), timeout=60) as r:
                data = r.read()
            (OUT / f"{name}.png").write_bytes(data)
            print("OK", name, len(data))
            break
        except Exception as e:  # 423 while running
            time.sleep(6)
    else:
        print("FAIL", name)
