"""Run 57 lane D: fetch every PixelLab job of a batch listed in tools/r57d/jobs.txt ("<batch> <seed> <job id>" lines) into
proofs/r57/d/batches/<batch>/cand_<seed>.png and lay the candidates on ONE grid at 1x beside our kept art (the hero, the Grenadier, the Mule,
the Warden's Eye: LANE_RULES GENERATIONS), plus a nearest-neighbour 4x copy (_4x.png) and a 2x copy (_2x.png) for reading.
python tools/r57d/batch.py <batch> [--bg=r,g,b]       (a job not done yet is skipped and named)"""
from __future__ import annotations

import sys
import time
import urllib.request
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "proofs/r57/d/batches"


def kin() -> list[Image.Image]:
    hero = Image.open(ROOT / "assets/approved/hero_pl/idle.png").convert("RGBA").crop((0, 0, 64, 64))
    gr = Image.open(ROOT / "assets/enemies/wl_grenadier_r43/wl_grenadier_r43.png").convert("RGBA").crop((0, 0, 62, 50))
    mu = Image.open(ROOT / "assets/enemies/wl_mule_r43/wl_mule_r43.png").convert("RGBA").crop((0, 0, 86, 88))
    ey = Image.open(ROOT / "assets/bosses/wasteland/eye_r43.png").convert("RGBA").crop((0, 0, 128, 96))
    return [hero, gr, mu, ey]


def fetch(job: str, p: Path) -> bool:
    if p.exists():
        return True
    url = f"https://api.pixellab.ai/mcp/images/{job}/download?index=0"
    for _ in range(3):
        try:
            with urllib.request.urlopen(url, timeout=60) as r:
                data = r.read()
            if data[:4] != b"\x89PNG":
                return False
            p.write_bytes(data)
            return True
        except Exception as e:  # noqa: BLE001
            print("retry", job, e)
            time.sleep(2)
    return False


def main() -> None:
    batch = sys.argv[1]
    opt = {a[2:].split("=")[0]: a.split("=", 1)[1] for a in sys.argv[2:] if a.startswith("--")}
    bg = tuple(int(v) for v in opt.get("bg", "44,40,52").split(",")) + (255,)
    rows = [ln.split() for ln in (ROOT / "tools/r57d/jobs.txt").read_text().splitlines() if ln.strip() and not ln.startswith("#")]
    rows = [r for r in rows if r[0] == batch]
    folder = OUT / batch
    folder.mkdir(parents=True, exist_ok=True)
    cands: list[tuple[str, Image.Image]] = []
    for _, seed, job in rows:
        p = folder / f"cand_{seed}.png"
        if fetch(job, p):
            cands.append((seed, Image.open(p).convert("RGBA")))
        else:
            print("not ready:", seed, job)
    if not cands:
        return
    ref = kin()
    cw = max(c.width for _, c in cands)
    ch = max([c.height for _, c in cands] + [r.height for r in ref])
    rw = sum(r.width for r in ref) + 4 * len(ref)
    W = rw + (cw + 6) * len(cands) + 6
    H = ch + 14
    g = Image.new("RGBA", (W, H), bg)
    d = ImageDraw.Draw(g)
    x = 4
    for r in ref:
        g.alpha_composite(r, (x, ch - r.height))
        x += r.width + 4
    d.text((4, ch + 2), "kept: hero, grenadier, mule, eye", fill=(200, 200, 200, 255))
    for seed, c in cands:
        g.alpha_composite(c, (x, ch - c.height))
        d.text((x + 2, ch + 2), f"seed {seed}", fill=(230, 230, 120, 255))
        x += cw + 6
    g.save(OUT / f"{batch}_1x.png")
    g.resize((W * 2, H * 2), Image.NEAREST).save(OUT / f"{batch}_2x.png")
    g.resize((W * 4, H * 4), Image.NEAREST).save(OUT / f"{batch}_4x.png")
    print("grid", OUT / f"{batch}_1x.png", len(cands), "candidates")


if __name__ == "__main__":
    main()
