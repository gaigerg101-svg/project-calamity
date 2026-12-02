#!/usr/bin/env python3
"""a_fx_build: Run 22 lane A effect sheets (hit and upgrade looks). The pipeline of tools/r21/fx_r21c_build.py (pixelfx render, fx_import validation,
assets/approved/fx/<id>/, catalog) with its own recipes and catalog, plus a 1 px ink outline round every opaque pixel of every cell (alpha stays 0/255):

  tools/pixelfx/calamity-recipes-r22a.json -> data/fx_catalog_r22a.json   python tools/r22/a_fx_build.py all [--godot]
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
sys.path.insert(0, str(ROOT / "tools" / "arcs"))
sys.path.insert(0, str(ROOT / "tools" / "r20"))
import build_arcs  # noqa: E402
import fx_r6b_build  # noqa: E402
from spark_cands import outline  # noqa: E402

build_arcs.RECIPES = ROOT / "tools" / "pixelfx" / "calamity-recipes-r22a.json"
build_arcs.CATALOG = ROOT / "data" / "fx_catalog_r22a.json"
_inner = build_arcs.render


def _trim(png: Path, js: Path) -> None:
    """A hit look starts the tick it lands: drop the leading frames that show (almost) nothing (a pixelfx wind-up) and the `act` timing (not a move)."""
    import numpy as np
    from PIL import Image
    meta = json.loads(js.read_text(encoding="utf-8"))
    px = meta["meta"]["pixelfx"]
    n, rows = int(px["frames"]), len(px["angles"])
    cw, ch = px["frameSize"]
    im = Image.open(png).convert("RGBA")
    a = np.array(im)[..., 3] == 255
    lead = n
    for r in range(rows):
        for c in range(n):
            if int(a[r * ch:(r + 1) * ch, c * cw:(c + 1) * cw].sum()) >= 4:
                lead = min(lead, c)
                break
    lead = 0 if lead >= n else lead
    px.pop("act", None)
    if lead > 0:
        m = n - lead
        out = Image.new("RGBA", (m * cw, rows * ch), (0, 0, 0, 0))
        frames = []
        for r in range(rows):
            for c in range(m):
                out.paste(im.crop(((c + lead) * cw, r * ch, (c + lead + 1) * cw, (r + 1) * ch)), (c * cw, r * ch))
                fr = dict(meta["frames"][r * n + c + lead])
                fr["frame"] = {"x": c * cw, "y": r * ch, "w": cw, "h": ch}
                fr["filename"] = "%s %d" % (fr["filename"].rsplit(" ", 1)[0], c)
                frames.append(fr)
        meta["frames"] = frames
        for r, t in enumerate(meta["meta"]["frameTags"]):
            t["from"], t["to"] = r * m, r * m + m - 1
        meta["meta"]["size"] = {"w": m * cw, "h": rows * ch}
        px["frames"] = m
        px["columns"] = m
        out.save(png)
        print("  trimmed %d leading frames of %s" % (lead, png.stem))
    js.write_text(json.dumps(meta, indent=1), encoding="utf-8")


def _render_outlined(gid: str, r: dict):
    png, js = _inner(gid, r)
    if r.get("outline", True):
        outline(png, json.loads(js.read_text(encoding="utf-8")))
    _trim(png, js)
    return png, js


build_arcs.render = _render_outlined

if __name__ == "__main__":
    raise SystemExit(fx_r6b_build.main())
