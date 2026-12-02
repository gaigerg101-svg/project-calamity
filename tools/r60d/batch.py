"""Run 60 lane D: fetch every PixelLab job of a batch listed in tools/r60d/jobs.txt ("<batch> <seed> <job id>") into
proofs/r60/d/batches/<batch>/cand_<seed>.png and lay the candidates on ONE grid at 1x on the arena's dark (each candidate is the whole in-context
canvas: the hero and Seren beside the new drawing), plus a 3x copy for reading. A job not done yet is skipped and named.
python tools/r60d/batch.py <batch> [<batch> ...] [--bg=r,g,b]"""
from __future__ import annotations

import sys
import time
import urllib.request
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "proofs/r60/d/batches"


def fetch(job: str, p: Path) -> bool:
    if p.exists():
        return True
    url = f"https://api.pixellab.ai/mcp/images/{job}/download?index=0"
    for _ in range(2):
        try:
            with urllib.request.urlopen(url, timeout=60) as r:
                data = r.read()
            if data[:4] != b"\x89PNG":
                return False
            p.write_bytes(data)
            return True
        except Exception as e:  # noqa: BLE001
            print("  not yet", job, str(e)[:60])
            time.sleep(1)
    return False


def grid(batch: str, bg: tuple[int, int, int, int]) -> Path | None:
    folder = OUT / batch
    ims = [(p.stem, Image.open(p).convert("RGBA")) for p in sorted(folder.glob("cand_*.png"))]
    if not ims:
        return None
    w = max(i.width for _, i in ims)
    h = max(i.height for _, i in ims)
    g = Image.new("RGBA", (w * len(ims) + 4 * (len(ims) - 1), h), bg)
    for k, (_, im) in enumerate(ims):
        g.alpha_composite(im, (k * (w + 4), 0))
    p1 = folder / f"{batch}_1x.png"
    g.save(p1)
    g.resize((g.width * 3, g.height * 3), Image.NEAREST).save(folder / f"{batch}_3x.png")
    return p1


def main() -> None:
    opt = {a[2:].split("=")[0]: a.split("=", 1)[1] for a in sys.argv[1:] if a.startswith("--")}
    bg = tuple(int(v) for v in opt.get("bg", "30,26,40").split(",")) + (255,)
    batches = [a for a in sys.argv[1:] if not a.startswith("--")]
    rows = [ln.split() for ln in (ROOT / "tools/r60d/jobs.txt").read_text().splitlines() if ln.strip() and not ln.startswith("#")]
    for b in batches:
        folder = OUT / b
        folder.mkdir(parents=True, exist_ok=True)
        for r in [r for r in rows if r[0] == b]:
            ok = fetch(r[2], folder / f"cand_{r[1]}.png")
            print(b, r[1], "ok" if ok else "PENDING")
        print(grid(b, bg))


if __name__ == "__main__":
    main()
