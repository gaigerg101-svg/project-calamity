"""Run 47 lane A: the boil step on a whole CLIP's segments (the chosen candidate, tools/r47/boil_lab.py), written back into the segment folders.

The segments of one clip are played one after the other, so the texture lock runs over the WHOLE sequence (refs and new drawings of every
segment, a shared pinned key pose counted once): that is what smooths the joins between takes (separate pixminimax jobs redraw the texture).
The pinned r15 drawings are never changed (they are the anchors); only NEW drawings are recoloured, never an outline or glow pixel; alpha
untouched (silhouette IoU 1.0). frames.png is backed up once as frames_raw.png.

  python tools/r47/boil_clip.py <segA> <segB> ... [--cand=e|a|b|c] [--root=assets/bosses/desire_r47/src/hall] [--dry]
  <seg> is a segment id under --root or a folder path. Prints the boil (local + motion-compensated) of the played sequence before / after.
"""
from __future__ import annotations

import json
import shutil
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/r47"))
import boil_lab as L  # noqa: E402
import boil_local as BL  # noqa: E402
import clean_desire as CD  # noqa: E402

CELL_W = CD.CELL[0]


def run(seg_dirs: list[Path], cand: str, dry: bool, **kw: object) -> dict:
    metas = []
    cells: list[np.ndarray] = []
    glows: list[np.ndarray] = []
    tags: list[tuple[int, int] | None] = []  # (segment, new index) for a new drawing, None for a pinned ref
    last_ref: int | None = None
    for si, d in enumerate(seg_dirs):
        cs, gs, meta = CD.sequence_cells(d)
        metas.append(meta)
        for e, c, g in zip(meta["sequence"], cs, gs):
            if "ref" in e:
                if last_ref == e["ref"] and tags and tags[-1] is None:
                    continue  # a shared key pose at a join: one frame
                last_ref = e["ref"]
                tags.append(None)
            else:
                last_ref = None
                tags.append((si, e["new"]))
            cells.append(c)
            glows.append(g)
    fn = {"a": L.flowlock, "b": L.modefilter, "c": L.endwarp, "e": L.lockmode}[cand]
    out = fn(cells, glows, **kw)
    res = [cells[i] if tags[i] is None else out[i] for i in range(len(cells))]
    mc0, _ = L.boil_mc(cells)
    mc1, _ = L.boil_mc(res)
    g = L.guards(cells, res, glows)
    new_px = sum(int(np.any(a != b, -1).sum()) for a, b in zip(cells, res))
    print(f"{len(cells)} drawings ({sum(t is not None for t in tags)} new): local boil {BL.clip_number(cells):.3f} -> {BL.clip_number(res):.3f}, "
          f"mc {mc0:.3f} -> {mc1:.3f}; off-palette {g['off_palette']} outline {g['outline_changed_px']} glow {g['glow_changed_px']} alpha {g['alpha_changed_px']}; pixels recoloured {new_px}")
    if dry:
        return {"before": (BL.clip_number(cells), mc0), "after": (BL.clip_number(res), mc1)}
    for si, d in enumerate(seg_dirs):
        fr_path = d / "frames.png"
        raw = d / "frames_raw.png"
        if not raw.exists():
            shutil.copyfile(fr_path, raw)
        strip = np.array(Image.open(raw).convert("RGBA"))
        for i, t in enumerate(tags):
            if t is not None and t[0] == si:
                k = t[1]
                strip[:, k * CELL_W:(k + 1) * CELL_W] = res[i]
        Image.fromarray(strip).save(fr_path)
        metas[si]["source"]["boil_step"] = {"cand": cand, "tool": "tools/r47/boil_lab.py", "clip_drawings": len(cells)}
        (d / "seg.json").write_text(json.dumps(metas[si], separators=(",", ":")), encoding="utf-8")
    return {"before": (BL.clip_number(cells), mc0), "after": (BL.clip_number(res), mc1)}


def main(argv: list[str]) -> int:
    pos = [a for a in argv[1:] if not a.startswith("--")]
    o = dict(a[2:].split("=", 1) if "=" in a else (a[2:], "") for a in argv[1:] if a.startswith("--"))
    if not pos:
        print(__doc__)
        return 1
    root = Path(o.get("root", "assets/bosses/desire_r47/src/hall"))
    if not root.is_absolute():
        root = ROOT / root
    dirs = [Path(p) if Path(p).exists() else root / p for p in pos]
    run(dirs, o.get("cand", "e"), "dry" in o, w=int(o.get("w", 2)), k=int(o.get("k", 6)), maxf=float(o.get("maxf", 12)), band=float(o.get("band", 90)))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
