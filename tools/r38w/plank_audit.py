"""Run 39 XW: list every plank of the R38 Snow and how it is held (strut / pole / open-air). usage: python tools/r38w/plank_audit.py [scene ...]"""
import json
import os
import random
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "r37a"))
os.environ["SNOW_DATA_NAME"] = "x_r38"
import snow_play as sp  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]


def audit(scene: str) -> list:
    sp.SCENE = scene
    sp.apply_scene_palette()
    data = json.loads((ROOT / "data" / "snow" / f"{scene}_r38.json").read_text(encoding="utf-8"))
    sp.TOP = int(data.get("top", -360))
    sp.H = int(data.get("bottom", 360)) - sp.TOP
    res = []
    for i, c in enumerate(data["chunks"]):
        x0 = int(c["x0"])
        scp = ROOT / c["path"].replace("res://", "")
        ground = []
        for j in (i - 1, i, i + 1):
            if 0 <= j < len(data["chunks"]):
                gj = sp.read_export(ROOT / data["chunks"][j]["path"].replace("res://", ""), "ground", "poly")
                off = int(data["chunks"][j]["x0"]) - x0
                ground += [[[px + off, py] for px, py in poly] for poly in gj]
        plats = sp.read_export(scp, "platforms", "rect")
        out, _ = sp.paint_ground(ground, 0, random.Random(3700 + i), x0)
        al = out[..., 3] > 0
        for px_, py_, pw, _ph in plats:
            if pw >= 300:
                continue
            lx = int(px_)
            y0 = int(py_ - sp.TOP)
            how = "open"
            sup = None
            for side in (-1, 1):
                xs = (lx - 1, lx - 34, -1) if side < 0 else (lx + int(pw), lx + int(pw) + 34, 1)
                for X in range(xs[0], xs[1], xs[2]):
                    if 0 <= X < sp.CW and sp._rock_at_row(al, min(sp.H - 1, y0 + 34), X, xs[2]):
                        sup = (side, X)
                        break
                if sup:
                    break
            if sup:
                how = "strut"
            elif any(al[min(sp.H - 1, y0 + 12):min(sp.H, y0 + 150), max(0, min(sp.CW - 1, e_))].any() for e_ in (lx + 5, lx + int(pw) - 6)):
                gys = []
                for ex in (lx + 5, lx + int(pw) - 6):
                    col = al[min(sp.H - 1, y0 + 12):, ex] if 0 <= ex < sp.CW else np.zeros(1, bool)
                    gys.append(int(np.argmax(col)) + 12 if col.any() and col[:150 - 12 + 1].any() else None)
                how = "pole" if all(g for g in gys) else "pole1"
            else:
                how = "open>" + (sp.sky_support(out.copy(), al, lx, int(pw), y0, x0) or "NONE")
            res.append((scene, c["id"], x0 + lx, int(py_), int(pw), how))
    return res


if __name__ == "__main__":
    for sc in (sys.argv[1:] or ["trail", "falls", "ridge", "mountain"]):
        for r in audit(sc):
            print(*r)
