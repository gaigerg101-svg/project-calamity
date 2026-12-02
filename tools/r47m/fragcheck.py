"""Run 47 lane M: the fragment audit (Block B 2). For every new drawing of every segment of src/fall and src/cloister: the 8-connected components of the body other than the biggest one
and other than the halo arc (a component that holds glow pixels) = FRAGMENTS (specks, stray strokes, dotted halo bits). Per drawing: number of fragments, their sizes; compared to the
pinned r15 ends (r15 draws a few sparks/drips itself). Flags a drawing with more fragments than max(pinned ends) + 2 or a fragment bigger than 14 px.
  python tools/r47m/fragcheck.py [fall|cloister] [--list]"""
import json, sys
from pathlib import Path
import numpy as np
from PIL import Image
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "r47"))
import clean_desire as cd

ROOT = Path(__file__).resolve().parents[2]
at = cd.atlas()
CW, CH = 160, 128


def frags(a: np.ndarray, glow: np.ndarray | None):
    m = a[..., 3] > 0
    lab, n = cd.components(m)
    if n <= 1:
        return []
    sizes = np.bincount(lab.ravel(), minlength=n + 1)
    sizes[0] = 0
    big = int(sizes.argmax())
    out = []
    for k in range(1, n + 1):
        if k == big:
            continue
        mk = lab == k
        if glow is not None and (mk & (glow[..., 3] > 0)).any():
            continue  # the halo arc
        out.append(int(mk.sum()))
    return sorted(out, reverse=True)


def pin_frags(idx: int):
    cell = at.cell(idx) if hasattr(at, "cell") else None
    a = np.array(cell)
    gl = None
    try:
        gl = np.array(at.glow_cell(idx))
    except Exception:
        pass
    return frags(a, gl)


def main() -> None:
    phases = [a for a in sys.argv[1:] if not a.startswith("--")] or ["fall", "cloister"]
    flagged = 0
    total = 0
    for ph in phases:
        base = ROOT / "assets/bosses/desire_r47/src" / ph
        for d in sorted(base.iterdir()):
            sj = d / "seg.json"
            if not sj.exists():
                continue
            meta = json.loads(sj.read_text())
            n = int(meta.get("n", 0))
            if n == 0:
                continue
            body = np.array(Image.open(d / "frames.png").convert("RGBA"))
            glow = np.array(Image.open(d / "glow.png").convert("RGBA"))
            pa, pb = meta.get("pin_first"), meta.get("pin_last")
            ref = []
            for p in (pa, pb):
                if p is not None:
                    try:
                        ref.append(len(pin_frags(int(p))))
                    except Exception:
                        pass
            cap = (max(ref) if ref else 0) + 2
            for f in range(n):
                a = body[:, f * CW:(f + 1) * CW]
                g = glow[:, f * CW:(f + 1) * CW]
                fr = frags(a, g)
                total += 1
                if len(fr) > cap or (fr and fr[0] > 14):
                    flagged += 1
                    print(f"{ph}/{d.name}:{f}  fragments {len(fr)} sizes {fr[:8]}  (pins {ref}, cap {cap})")
    print(f"fragcheck: {flagged} flagged of {total} drawings")


main()
