"""Run 47 lane M: the 3x re-read (Block B 2). Every new drawing of src/fall and src/cloister (identical pixels de-duplicated), tight-cropped, composited at 3x on the slate
background, in sheets of <= 3 rows that fit 2000 px; each tile is labelled seg:frame (a * marks a fragmentcheck flag).  python tools/r47m/sheets3x.py [fall|cloister]
-> proofs/r47/m/sheets3x/<phase>_NN.png"""
import hashlib, json, sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
CW, CH = 160, 128
BG = (36, 42, 70, 255)


def main() -> None:
    phases = [a for a in sys.argv[1:] if not a.startswith("--")] or ["fall", "cloister"]
    out = ROOT / "proofs/r47/m/sheets3x"
    out.mkdir(parents=True, exist_ok=True)
    for ph in phases:
        tiles = []
        seen = set()
        base = ROOT / "assets/bosses/desire_r47/src" / ph
        for d in sorted(base.iterdir()):
            sj = d / "seg.json"
            if not sj.exists():
                continue
            n = int(json.loads(sj.read_text()).get("n", 0))
            if n == 0:
                continue
            im = Image.open(d / "frames.png").convert("RGBA")
            for f in range(n):
                c = im.crop((f * CW, 0, (f + 1) * CW, CH))
                h = hashlib.md5(c.tobytes()).hexdigest()
                if h in seen:
                    continue
                seen.add(h)
                tiles.append((f"{d.name}:{f}", c))
        print(ph, len(tiles), "unique drawings")
        i = 0
        k = 0
        while i < len(tiles):
            # grow a chunk while the union bbox keeps >= 4 columns in 2000 px
            chunk = tiles[i:i + 24]
            boxes = [np.array(c)[..., 3] > 0 for _, c in chunk]
            ys = [np.where(b.any(1))[0] for b in boxes]
            xs = [np.where(b.any(0))[0] for b in boxes]
            y0 = min(y.min() for y in ys if len(y)) - 2
            y1 = max(y.max() for y in ys if len(y)) + 3
            x0 = min(x.min() for x in xs if len(x)) - 2
            x1 = max(x.max() for x in xs if len(x)) + 3
            bw, bh = x1 - x0, y1 - y0
            cols = max(2, 2000 // (3 * bw + 8))
            take = cols * max(1, min(3, 1100 // (3 * bh + 14)))
            chunk = chunk[:take]
            rows = (len(chunk) + cols - 1) // cols
            W = Image.new("RGBA", (cols * (3 * bw + 8), rows * (3 * bh + 14)), BG)
            dr = ImageDraw.Draw(W)
            for j, (lab, c) in enumerate(chunk):
                cx, cy = (j % cols) * (3 * bw + 8), (j // cols) * (3 * bh + 14)
                t = c.crop((x0, y0, x1, y1)).resize((3 * bw, 3 * bh), Image.NEAREST)
                W.alpha_composite(t, (cx + 4, cy + 12))
                dr.text((cx + 4, cy + 1), lab, fill=(200, 205, 225, 255))
            k += 1
            W.convert("RGB").save(out / f"{ph}_{k:02d}.png")
            print(f"  {ph}_{k:02d}.png  {len(chunk)} tiles  {W.size}  first {chunk[0][0]}  last {chunk[-1][0]}")
            i += len(chunk)


main()
