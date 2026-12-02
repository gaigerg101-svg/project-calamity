"""Run 55 lane A: download a PixelLab job's candidates and lay them on ONE grid at 1x (+ a 4x copy) beside our kept art (LANE_RULES GENERATIONS).
python tools/r55a/fetch_batch.py <job_id> <n> <NN_what> <kept art png> [<kept art png> ...]
Writes proofs/r55/a/batches/<NN_what>/cand_<i>.png, <NN_what>_1x.png, <NN_what>_4x.png (each candidate numbered under its cell)."""
import sys
import time
import urllib.request
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]


def fetch(job: str, n: int, folder: Path) -> list[Path]:
    folder.mkdir(parents=True, exist_ok=True)
    out = []
    for i in range(n):
        p = folder / f"cand_{i:02d}.png"
        if not p.exists():
            url = f"https://api.pixellab.ai/mcp/images/{job}/download?index={i}"
            for _ in range(3):
                try:
                    with urllib.request.urlopen(url, timeout=60) as r:
                        p.write_bytes(r.read())
                    break
                except Exception as e:  # noqa: BLE001
                    print("retry", i, e)
                    time.sleep(3)
        out.append(p)
    return out


def grid(cands: list[Path], kept: list[Path], out1: Path, out4: Path, cols: int = 8) -> None:
    ims = [Image.open(p).convert("RGBA") for p in cands if p.exists()]
    ks = [Image.open(p).convert("RGBA") for p in kept]
    cw = max(im.width for im in ims + ks) + 2
    chh = max(im.height for im in ims + ks) + 9
    rows = 1 + (len(ims) + cols - 1) // cols
    g = Image.new("RGBA", (cols * cw, rows * chh), (40, 40, 52, 255))
    d = ImageDraw.Draw(g)
    for j, k in enumerate(ks):
        g.alpha_composite(k, (j * cw + 1, 1))
        d.text((j * cw + 1, chh - 9), "kept", fill=(120, 200, 120, 255))
    for i, im in enumerate(ims):
        x, y = (i % cols) * cw + 1, (1 + i // cols) * chh + 1
        g.alpha_composite(im, (x, y))
        d.text((x, y + chh - 10), str(i), fill=(220, 220, 220, 255))
    out1.parent.mkdir(parents=True, exist_ok=True)
    g.save(out1)
    g.resize((g.width * 4, g.height * 4), Image.NEAREST).save(out4)
    print("wrote", out1, g.size)


if __name__ == "__main__":
    job, n, what = sys.argv[1], int(sys.argv[2]), sys.argv[3]
    folder = ROOT / "proofs/r55/a/batches" / what
    c = fetch(job, n, folder)
    grid(c, [Path(a) for a in sys.argv[4:]], ROOT / "proofs/r55/a/batches" / f"{what}_1x.png", ROOT / "proofs/r55/a/batches" / f"{what}_4x.png")
