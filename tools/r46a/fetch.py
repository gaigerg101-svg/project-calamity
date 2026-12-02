"""Run 46 lane A: download a PixelLab job's frames (no-auth download URL, no key) into assets/bosses/rimefang_r46/src/takes/<take>/f<i>.png.
  python tools/r46a/fetch.py <take> [<take> ...]      (ids in tools/r46a/jobs.json; pixminimax returns frames+1 images, v3 returns frames)"""
from __future__ import annotations
import json, sys, urllib.request, concurrent.futures as cf
from pathlib import Path
ROOT = Path(__file__).resolve().parents[2]
JOBS = json.loads((Path(__file__).parent / "jobs.json").read_text())
def one(url: str, dst: Path) -> int:
    try:
        with urllib.request.urlopen(url, timeout=40) as r:
            dst.write_bytes(r.read()); return 200
    except Exception as e:  # 423 = not ready
        return getattr(e, "code", 0) or 0
def fetch(take: str) -> str:
    j = JOBS[take]
    n = j["frames"] + (1 if j["tool"] == "animate_image_pixminimax" else 0)
    d = ROOT / "assets/bosses/rimefang_r46/src/takes" / take
    d.mkdir(parents=True, exist_ok=True)
    first = one(f"https://api.pixellab.ai/mcp/images/{j['job']}/download?index=0", d / "f0.png")
    if first != 200:
        return f"{take}: not ready ({first})"
    with cf.ThreadPoolExecutor(8) as ex:
        codes = list(ex.map(lambda i: one(f"https://api.pixellab.ai/mcp/images/{j['job']}/download?index={i}", d / f"f{i}.png"), range(1, n)))
    return f"{take}: {1 + codes.count(200)}/{n} frames"
if __name__ == "__main__":
    for t in sys.argv[1:]:
        print(fetch(t))
