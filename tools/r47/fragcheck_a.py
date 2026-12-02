"""Run 47 lane A: M's fragment audit (tools/r47m/fragcheck.py) generalised to the Hall (160x128) and the true form (176x168, R47_ATLAS=true) + the two checks of M's Block B tidy:
(a) a pin whose own arc is a BODY-DRAWN ring of 40-60 px with no glow (r15's 120, 616, 617: bigger than the cleaner's 45 px arc detector, so the model's own ring would stay beside the stamp);
(b) a socket more than 2 px from the drawing's silhouette (sockets computed before the despeckle can sit on a floating dot).
  python tools/r47/fragcheck_a.py hall|true"""
from __future__ import annotations

import json
import os
import sys
from pathlib import Path

PH = sys.argv[1] if len(sys.argv) > 1 else "hall"
if PH == "true":
    os.environ["R47_ATLAS"] = "true"
import numpy as np  # noqa: E402
from PIL import Image  # noqa: E402

sys.path.insert(0, str(Path(__file__).resolve().parent))
import clean_desire as cd  # noqa: E402

ROOT = cd.ROOT
at = cd.atlas()
CW, CH = cd.CELL


def frags(a: np.ndarray, glow: np.ndarray | None) -> list[int]:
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
            continue
        out.append(int(mk.sum()))
    return sorted(out, reverse=True)


def main() -> None:
    base = ROOT / "assets/bosses/desire_r47/src" / PH
    flagged = total = ring_pins = sock_bad = 0
    ring_seen: set[int] = set()
    for d in sorted(base.iterdir()):
        sj = d / "seg.json"
        if not sj.exists():
            continue
        meta = json.loads(sj.read_text(encoding="utf-8"))
        n = int(meta.get("n", 0))
        if n == 0:
            continue
        body = np.array(Image.open(d / "frames.png").convert("RGBA"))
        glow = np.array(Image.open(d / "glow.png").convert("RGBA"))
        pins = [p for p in (meta.get("pin_first"), meta.get("pin_last")) if p is not None]
        ref = []
        for p in pins:
            c = at.cell(int(p))
            try:
                g = at.glow_cell(int(p))
            except Exception:
                g = None
            ref.append(len(frags(np.array(c), np.array(g) if g is not None else None)))
            arc = cd.r15_arc(int(p))
            if arc is not None and 40 <= len(arc[0]) <= 60 and not any(q[3] for q in arc[0]) and int(p) not in ring_seen:
                ring_seen.add(int(p))
                ring_pins += 1
                print(f"(a) {PH}/{d.name}: pin {p} has a body-drawn ring of {len(arc[0])} px with no glow")
        cap = (max(ref) if ref else 0) + 2
        for f in range(n):
            a = body[:, f * CW:(f + 1) * CW]
            g = glow[:, f * CW:(f + 1) * CW]
            fr = frags(a, g)
            total += 1
            if len(fr) > cap or (fr and fr[0] > 14):
                flagged += 1
                print(f"{PH}/{d.name}:{f}  fragments {len(fr)} sizes {fr[:8]}  (pins {ref}, cap {cap})")
            mask = a[..., 3] > 0
            for key, v in meta["sockets"][f].items():
                if key == "feet":
                    continue
                x, y = int(v[0]), int(v[1])
                if 0 <= y < CH and 0 <= x < CW and not mask[y, x]:
                    ys, xs = np.where(mask)
                    dist = float(np.sqrt(((xs - x) ** 2 + (ys - y) ** 2).min())) if len(xs) else 99.0
                    if dist > 2.0:
                        sock_bad += 1
                        print(f"(b) {PH}/{d.name}:{f} socket {key} {v} is {dist:.1f} px off the silhouette")
                        break
    print(f"fragcheck_a {PH}: {flagged} drawings flagged of {total}; ring pins {ring_pins}; drawings with a socket > 2 px off {sock_bad}")


main()
