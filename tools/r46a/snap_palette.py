"""Snap every off-palette colour of a strip to its nearest art/palette.json colour (the tell variants' ramps carried 3 colours outside the
palette: #6a1224, #ff5a5a, #9a6a10). Gold stays allowed only in *_gold files.  python tools/r46a/snap_palette.py <png> [<png> ...]"""
import sys
from pathlib import Path
import numpy as np
from PIL import Image
sys.path.insert(0, str(Path(__file__).resolve().parent))
import clean as C  # noqa: E402
pj = C.palette_json()
for p in sys.argv[1:]:
    pal = pj if p.endswith("_gold.png") else np.array([c for c in pj.tolist() if tuple(c) not in C.GOLD], dtype=np.int32)
    pset = {tuple(c) for c in pal.tolist()}
    a = np.array(Image.open(p).convert("RGBA"))
    m = a[..., 3] > 0
    rgb = a[..., :3][m].astype(np.int32)
    # the danger ramp maps to the palette's own crimson steps (nearest-colour would turn the hot step salmon)
    EXPLICIT = {(0x6a, 0x12, 0x24): (0x9a, 0x1d, 0x3c), (0xb0, 0x20, 0x3a): (0xe0, 0x31, 0x4a), (0xff, 0x5a, 0x5a): (0xff, 0x3b, 0x2f)}
    for src, dst in EXPLICIT.items():
        hit = (rgb == np.array(src)).all(-1)
        rgb[hit] = dst
    off = np.array([tuple(c) not in pset for c in rgb.tolist()])
    if off.any():
        fix = rgb[off]
        rgb[off] = pal[C._nearest(fix, pal)]
    a[..., :3][m] = rgb.astype(np.uint8)
    Image.fromarray(a).save(p)
    print(Path(p).name, "snapped", int(off.sum()))
