"""Run 60 lane D: the exe icon (U5, for lane F): the crook and its opal lantern on dark violet (the lead: his eye or the crook-and-lantern, opal on
dark, no gold), drawn NATIVELY at each size by PixelLab (create_image_pro: 64 px batch I1 #11, 48 px I2_icon48 #2, 32 px I2_icon32 #2); 16 px is
the 32 px drawing pooled 2x2 (the brightest pixel where the lantern is, else the darkest: the outline survives); 256 px is the 64 px x4 nearest.
python tools/r60d/icon60.py -> proofs/r60/d/icon/icon_<size>.png, icon.ico (16, 32, 48, 64, 256), icon_sheet_4x.png"""
from __future__ import annotations

from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
B = ROOT / "proofs/r60/d/batches"
OUT = ROOT / "proofs/r60/d/icon"
PICK = {64: B / "I1_icon_crook/cand_11.png", 48: B / "I2_icon48/cand_02.png", 32: B / "I2_icon32/cand_02.png"}


def pool16(a: np.ndarray) -> np.ndarray:
    out = np.zeros((16, 16, 4), np.uint8)
    for y in range(16):
        for x in range(16):
            blk = a[2 * y:2 * y + 2, 2 * x:2 * x + 2].reshape(4, 4)
            lum = blk[:, :3].astype(int).sum(axis=1)
            out[y, x] = blk[int(lum.argmax())] if lum.max() > 560 else blk[int(lum.argmin())]
    return out


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    ims = {s: Image.open(p).convert("RGBA") for s, p in PICK.items()}
    ims[16] = Image.fromarray(pool16(np.array(ims[32])))
    ims[256] = ims[64].resize((256, 256), Image.NEAREST)
    for s, im in ims.items():
        im.save(OUT / f"icon_{s}.png")
    ims[256].save(OUT / "icon.ico", sizes=[(16, 16), (32, 32), (48, 48), (64, 64), (256, 256)],
                  append_images=[ims[16], ims[32], ims[48], ims[64]])
    sheet = Image.new("RGBA", (16 + 32 + 48 + 64 + 256 + 60, 256), (255, 255, 255, 255))
    x = 10
    for s in (16, 32, 48, 64, 256):
        sheet.alpha_composite(ims[s], (x, 0))
        x += s + 10
    sheet.resize((sheet.width * 2, sheet.height * 2), Image.NEAREST).save(OUT / "icon_sheet_2x.png")
    chk = Image.open(OUT / "icon.ico")
    print("ico sizes", sorted(chk.info.get("sizes", [])))


if __name__ == "__main__":
    main()
