"""Run 56 lane A: download several PixelLab jobs (one image each, e.g. 4 seeds of an inpaint) and lay them on ONE grid at 1x (+ a 4x copy) beside our
kept art, each candidate also composited on its context when --ctx= is given (LANE_RULES GENERATIONS).
python tools/r56a/fetch56.py <NN_what> --jobs=<id,id,...> [--ctx=<context png the inpaint was drawn on>] [--kept=<png,png>]
Writes proofs/r56/a/batches/<NN_what>/cand_<i>.png, <NN_what>_1x.png, <NN_what>_4x.png."""
import sys
import urllib.request
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
BG = (40, 44, 58, 255)


def main() -> int:
    what = sys.argv[1]
    opt = {a[2:].split("=")[0]: a.split("=", 1)[1] for a in sys.argv[2:] if a.startswith("--")}
    jobs = [j for j in opt["jobs"].split(",") if j]
    folder = ROOT / "proofs" / "r56" / "a" / "batches" / what
    folder.mkdir(parents=True, exist_ok=True)
    cands: list[Image.Image] = []
    for i, j in enumerate(jobs):
        p = folder / f"cand_{i}.png"
        if not p.exists():
            urllib.request.urlretrieve(f"https://api.pixellab.ai/mcp/images/{j}/download", p)
        cands.append(Image.open(p).convert("RGBA"))
    ctx = Image.open(opt["ctx"]).convert("RGBA") if opt.get("ctx") else None
    kept = [Image.open(k).convert("RGBA") for k in opt.get("kept", "").split(",") if k]
    cells: list[tuple[str, Image.Image]] = [(f"kept {i}", k) for i, k in enumerate(kept)]
    for i, c in enumerate(cands):
        cells.append((f"cand {i}", c))
        if ctx is not None and ctx.size == c.size:
            comp = ctx.copy()
            comp.alpha_composite(c)
            cells.append((f"{i} in ctx", comp))
    w = max(c.width for _n, c in cells)
    h = max(c.height for _n, c in cells)
    sheet = Image.new("RGBA", (len(cells) * (w + 2), h + 12), BG)
    dr = ImageDraw.Draw(sheet)
    for i, (n, c) in enumerate(cells):
        sheet.paste(c, (i * (w + 2), 0), c)
        dr.text((i * (w + 2) + 1, h + 1), n, fill=(255, 230, 120, 255))
    sheet.save(folder.parent / f"{what}_1x.png")
    sheet.resize((sheet.width * 4, sheet.height * 4), Image.NEAREST).save(folder.parent / f"{what}_4x.png")
    print("grid ->", folder.parent / f"{what}_1x.png")
    return 0


if __name__ == "__main__":
    sys.exit(main())
