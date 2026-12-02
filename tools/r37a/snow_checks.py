"""Run 37 lane A: the colour discipline of the Snow's painted art (SNOW_LOOK_RULES S1, WORLD_PLAN section 1): every layer under art/arenas/snow/<scene>/ (bands, front pieces, play pictures).
  python tools/r37a/snow_checks.py [--out proofs/r37/a/checks.txt]
Per file: alpha only 0/255; every colour in art/palette.json (master + extended); NO parry gold (#ffc934 #fff08a), NO danger crimson (#ff3b2f #9a1d3c #e0314a #ff7a66), NO white (#f8f2e0 #ffffff);
luma p99.5 and the count of non-source pixels above luma 150 (the rose sun notch, the Rib's 1 px glaze and the lantern/fire hosts are sources: they are counted, listed, never hidden).
Exit 1 on any hard failure (translucent alpha, a colour outside the palette, gold, danger, white).
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
PAL = json.loads((ROOT / "art" / "palette.json").read_text(encoding="utf-8"))
OK = {e["hex"].lower().lstrip("#") for e in PAL["master"] + PAL["extended"]}
BAD = {"ffc934": "parry gold", "fff08a": "parry gold", "ff3b2f": "danger", "9a1d3c": "danger", "e0314a": "danger", "ff7a66": "danger", "f8f2e0": "white", "ffffff": "white"}


def main() -> int:
    out = []
    fails = 0
    for p in sorted((ROOT / "art" / "arenas" / "snow").rglob("*.png")):
        if "play_rim" in p.parts:
            continue
        a = np.array(Image.open(p).convert("RGBA"))
        m = a[..., 3] > 0
        al = np.unique(a[..., 3])
        flags = []
        if not set(al.tolist()) <= {0, 255}:
            flags.append("TRANSLUCENT %s" % al[(al > 0) & (al < 255)][:4].tolist()); fails += 1
        if not m.any():
            continue
        px = a[m][:, :3]
        keys = (px[:, 0].astype(np.uint32) << 16) | (px[:, 1].astype(np.uint32) << 8) | px[:, 2].astype(np.uint32)
        uk, cnt = np.unique(keys, return_counts=True)
        out_pal = [(("%06x" % int(k)), int(c)) for k, c in zip(uk, cnt) if ("%06x" % int(k)) not in OK]
        if out_pal:
            flags.append("OFF-PALETTE %s" % out_pal[:4]); fails += 1
        for k, c in zip(uk, cnt):
            h = "%06x" % int(k)
            if h in BAD:
                flags.append("%s %s x%d" % (BAD[h], h, int(c))); fails += 1
        l = 0.299 * px[:, 0] + 0.587 * px[:, 1] + 0.114 * px[:, 2]
        hi = int((l > 150).sum())
        out.append("%-52s %4dx%-4d p50 %5.1f p99.5 %5.1f max %5.1f  >150: %d  %s" % (str(p.relative_to(ROOT / "art" / "arenas" / "snow")), a.shape[1], a.shape[0], np.percentile(l, 50), np.percentile(l, 99.5), l.max(), hi, " ".join(flags) or "ok"))
    txt = "\n".join(out) + "\nRESULT %s (%d hard failures)\n" % ("GREEN" if fails == 0 else "RED", fails)
    print(txt)
    if "--out" in sys.argv:
        o = Path(sys.argv[sys.argv.index("--out") + 1])
        o.parent.mkdir(parents=True, exist_ok=True)
        o.write_text(txt, encoding="utf-8")
    return 0 if fails == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
