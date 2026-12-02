"""Run 47 lane M: the halo audit. For every new drawing of every segment (and the r15 pins for reference): the floating arc (opaque pixels outside the body's biggest
8-connected component, within the upper part of the drawing) -> its pixel count, its centroid, and its distance to the nearest body pixel. r15's own arcs float 3-10 px
from the body; flag a new drawing whose arc is > 12 px away, or that has an arc while neither pinned end has one.  python tools/r47m/halocheck.py [fall|cloister] [--all]"""
import json, sys
from pathlib import Path
import numpy as np
from PIL import Image
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "r47"))
import clean_desire as cd

ROOT = Path(__file__).resolve().parents[2]
at = cd.atlas()


def arc_stats(a: np.ndarray):
    m = a[..., 3] > 0
    lab, n = cd.components(m)
    if n <= 1:
        return None
    sizes = np.bincount(lab.ravel(), minlength=n + 1)
    sizes[0] = 0
    big = int(sizes.argmax())
    body = lab == big
    ys, xs = np.where(m & ~body)
    # arc-like floaters: small components in the upper 60 % of the drawing's body extent
    by, bx = np.where(body)
    if not len(by):
        return None
    top = by.min()
    sel = [(x, y) for x, y in zip(xs, ys) if y < top + 40]
    if len(sel) < 3:
        return None
    sx, sy = np.array(sel).T
    # distance of the floater's nearest pixel to the body
    d = min(float(np.hypot(bx - x, by - y).min()) for x, y in sel[:: max(1, len(sel) // 12)])
    return {"px": len(sel), "cx": float(sx.mean()), "cy": float(sy.mean()), "d": round(d, 1)}


def main() -> None:
    phases = [a for a in sys.argv[1:] if not a.startswith("--")] or ["fall", "cloister"]
    show_all = "--all" in sys.argv
    for ph in phases:
        src = ROOT / "assets/bosses/desire_r47/src" / ph
        for sd in sorted(p for p in src.iterdir() if (p / "seg.json").exists()):
            m = json.loads((sd / "seg.json").read_text())
            if m["n"] == 0:
                continue
            fr = np.array(Image.open(sd / "frames.png").convert("RGBA"))
            p0, p1 = m["pin_first"], m["pin_last"]
            s0, s1 = arc_stats(at.cell(p0)), arc_stats(at.cell(p1))
            rows = []
            for k in range(m["n"]):
                s = arc_stats(fr[:, k * 160:(k + 1) * 160])
                rows.append(s)
            bad = []
            for k, s in enumerate(rows):
                if s and (s["d"] > 12 or (s0 is None and s1 is None)):
                    bad.append((k, s))
            tag = f"{sd.name:14s} pins {p0}:{'arc' if s0 else '-'} {p1}:{'arc' if s1 else '-'}"
            if bad or show_all:
                print(tag, "FLAG" if bad else "ok", [(k, s["px"], s["d"]) for k, s in bad] if bad else "")
            if show_all:
                print("     ", [(k, (s["px"], s["d"]) if s else None) for k, s in enumerate(rows)])


if __name__ == "__main__":
    main()
