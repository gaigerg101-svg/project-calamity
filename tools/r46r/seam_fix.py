"""Run 46 lane R: repaint a join between two stacked panels with PixelLab inpaint (red team 4: "inpaint on the seam").

  python tools/r46r/seam_fix.py cut <band> <join_y> <out_dir>
      From art/wip/r46r/<band>_raw.png (stack.py writes it, ungraded) cuts two overlapping crops 458 x 256 centred on the join
      (A: x 0-458, B: x 310-768) and their masks (white = repaint): an 80-row band over the join; B's mask leaves x 310-384 as context
      (B is cut AFTER A's result is pasted, so the two halves meet inside painted pixels, not at a seam of their own).
  python tools/r46r/seam_fix.py keep <band> <join_y> <A|B> <result.png>
      Saves the repainted band only (the mask's rows and columns) as art/wip/r46r/panels/fix_<band>_<x>_<y>.png; stack.py pastes it.
"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
WIP = ROOT / "art" / "wip" / "r46r"
CW, CH = 458, 256
BAND = 80
CROPS = {"A": (0, 0, 458), "B": (310, 74, 458)}  # crop x, mask x0 inside the crop, mask x1


def box(join_y: int, which: str) -> tuple[int, int, int, int, int]:
    cx, mx0, mx1 = CROPS[which]
    cy = join_y + 24 - CH // 2  # centred on the overlap's middle
    my = CH // 2 - BAND // 2
    return cx, cy, mx0, mx1, my


def main() -> int:
    cmd, band, join_y = sys.argv[1], sys.argv[2], int(sys.argv[3])
    raw = Image.open(WIP / f"{band}_raw.png").convert("RGBA")
    if cmd == "cut":
        out = Path(sys.argv[4])
        out.mkdir(parents=True, exist_ok=True)
        for which in ("A", "B"):
            cx, cy, mx0, mx1, my = box(join_y, which)
            crop = raw.crop((cx, cy, cx + CW, cy + CH))
            flat = Image.new("RGBA", crop.size, (0, 0, 0, 255))
            flat.alpha_composite(crop)
            flat.save(out / f"seam_{band}_{join_y}_{which}.png")
            m = Image.new("L", (CW, CH), 0)
            m.paste(255, (mx0, my, mx1, my + BAND))
            m.save(out / f"seam_{band}_{join_y}_{which}_mask.png")
            print(f"{which}: crop ({cx}, {cy}) {CW}x{CH}, mask x {mx0}-{mx1} rows {my}-{my + BAND} -> {out}")
        return 0
    if cmd == "keep":
        which, res = sys.argv[4], Image.open(sys.argv[5]).convert("RGBA")
        cx, cy, mx0, mx1, my = box(join_y, which)
        part = res.crop((mx0, my, mx1, my + BAND))
        dest = WIP / "panels" / f"fix_{band}_{cx + mx0}_{cy + my}.png"
        part.save(dest)
        print(f"kept {which} -> {dest.relative_to(ROOT)} ({part.size[0]}x{part.size[1]} at {cx + mx0}, {cy + my})")
        return 0
    if cmd == "patch":  # patch <band> <crop_x> <crop_y> <mx0> <my0> <mx1> <my1> <out_dir>: a 344 x 192 crop (10 gens) and a mask in WORLD px
        cx, cy = join_y, int(sys.argv[4])  # (argv[3] is the crop's x here)
        cx = int(sys.argv[3])
        mx0, my0, mx1, my1 = (int(v) for v in sys.argv[5:9])
        out = Path(sys.argv[9])
        out.mkdir(parents=True, exist_ok=True)
        crop = raw.crop((cx, cy, cx + 344, cy + 192))
        flat = Image.new("RGBA", crop.size, (0, 0, 0, 255))
        flat.alpha_composite(crop)
        flat.save(out / f"patch_{band}_{cx}_{cy}.png")
        m = Image.new("L", (344, 192), 0)
        m.paste(255, (mx0 - cx, my0 - cy, mx1 - cx, my1 - cy))
        m.save(out / f"patch_{band}_{cx}_{cy}_mask.png")
        print(f"patch crop ({cx}, {cy}) 344x192, mask world ({mx0}, {my0})-({mx1}, {my1}) -> {out}")
        return 0
    if cmd == "keep_patch":  # keep_patch <band> <crop_x> <crop_y> <mx0> <my0> <mx1> <my1> <result.png> <order>
        cx, cy = int(sys.argv[3]), int(sys.argv[4])
        mx0, my0, mx1, my1 = (int(v) for v in sys.argv[5:9])
        res = Image.open(sys.argv[9]).convert("RGBA")
        part = res.crop((mx0 - cx, my0 - cy, mx1 - cx, my1 - cy))
        if "--match" in sys.argv:  # the repaint came out a step darker than its frame: one multiply to the mean light of a 16 px ring round it
            def luma(im: Image.Image) -> float:
                px = [p for p in im.getdata() if p[3]]
                return sum(0.299 * p[0] + 0.587 * p[1] + 0.114 * p[2] for p in px) / max(len(px), 1)
            ring = []
            for (x0, y0, x1, y1) in ((mx0 - 16, my0 - 16, mx1 + 16, my0), (mx0 - 16, my1, mx1 + 16, my1 + 16), (mx0 - 16, my0, mx0, my1), (mx1, my0, mx1 + 16, my1)):
                ring.append(luma(res.crop((x0 - cx, y0 - cy, x1 - cx, y1 - cy))))
            k = max(0.7, min(1.6, (sum(ring) / len(ring)) / max(luma(part), 1.0)))
            k = float(next((a.split("=", 1)[1] for a in sys.argv if a.startswith("--k=")), k))  # a hand value when the ring holds a bright thing (ice)
            part = part.point(lambda v: min(255, round(v * k)))
            part.putalpha(255)
            print(f"  matched the ring's light: x{k:.2f}")
        dest = WIP / "panels" / f"fix_{band}_{mx0}_{my0}_{sys.argv[10] if len(sys.argv) > 10 else '1'}.png"
        part.save(dest)
        print(f"kept patch -> {dest.relative_to(ROOT)}")
        return 0
    print(__doc__)
    return 1


if __name__ == "__main__":
    sys.exit(main())
