"""Run 55 lane A: identity drift of a redrawn frame against the rig's own bake of the SAME pose (the drawing the parts would have made): the share of
opaque pixels whose colour differs, after the best whole-frame shift within +-2 px. 0 = the redraw is the rig's drawing; a rigid-part method is 0 by
construction. python tools/r55a/drift55.py"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
for d in ("tools/r45m", "tools/r52e", "tools/r54e"):
    sys.path.insert(0, str(ROOT / d))
sys.path.insert(0, str(HERE))
import clipkit as ck  # noqa: E402

B = ROOT / "proofs/r55/a/batches"


def drift(a: Image.Image, b: Image.Image) -> float:
    x, y = np.array(a.convert("RGBA")), np.array(b.convert("RGBA"))
    best = 1.0
    for dy in range(-2, 3):
        for dx in range(-2, 3):
            yy = np.roll(np.roll(y, dy, 0), dx, 1)
            union = (x[..., 3] > 0) | (yy[..., 3] > 0)
            diff = ((x != yy).any(-1)) & union
            best = min(best, diff.sum() / max(1, union.sum()))
    return best


def main():
    import trooper55 as t
    import bake55
    import ram55
    import ram54
    import ram52
    t.ensure_src()
    ck.use_source_colours(t.SRC)
    P = t.parts_ii()
    s1 = t.bake_clip(t.STRIKE_II, P, "ii_strike")[0][1]
    ex = ck.snap(Image.open(B / "11_trooper_extreme/cand_00.png").convert("RGBA").crop((0, 0, 88, 74)))
    print("trooper (iii) extreme vs (ii) strike drawing 1:", round(drift(ex, s1), 3))
    kres = bake55.bake(t.rig(t.KEY14), None)
    for take in (1, 2, 3):
        d = B / f"04_trooper_skel_take{take}"
        if (d / "cand_13.png").exists():
            sk = [ck.snap(Image.open(d / f"cand_{i:02d}.png").convert("RGBA")) for i in range(14)]
            v = [drift(a, b) for a, (b, _, _) in zip(sk, kres)]
            print(f"trooper (iv) take {take} vs the rig's 14 poses: median", round(float(np.median(v)), 3), "max", round(max(v), 3))
    o = ram55.bake_all()
    st = o["charge_strike"][0]
    ex = ck.snap(Image.open(B / "12_ram_extreme/cand_00.png").convert("RGBA"))
    print("ram (iii) extreme vs the rig's strike drawing 0:", round(drift(ex, st[0]), 3))
    for take in (1, 2, 3):
        d = B / f"13_ram_skel_take{take}"
        if (d / "cand_05.png").exists():
            sk = [ck.snap(Image.open(d / f"cand_{i:02d}.png").convert("RGBA")) for i in range(6)]
            v = [drift(a, b) for a, b in zip(sk, st)]
            print(f"ram (iv) take {take} vs the rig's 6 gallop poses: median", round(float(np.median(v)), 3), "max", round(max(v), 3))


if __name__ == "__main__":
    main()
