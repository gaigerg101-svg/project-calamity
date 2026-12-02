"""Run 55 lane A: the still-part check (tools/r49r/still_parts.py's bar) for any clip whose drawings came from a rig pose (bake55: owner maps + part keys).
For every pair of NEIGHBOURING drawings, a part whose world transform (and the frame's ground shift) did not change must keep IDENTICAL pixels.
The frames compared may be the rig's own bake (methods i-ii), a bake with a drawn extreme swapped in (iii), or a PixelLab redraw on the rig's poses (iv):
the owner maps always come from the rig poses that drove the drawings, so a redraw that boils a still part counts as changed pixels.
still(frames, owners, keys) -> {"pairs", "compared_px", "changed_px", "share_changed"}
"""
from __future__ import annotations

import numpy as np
from PIL import Image


def still(frames: list[Image.Image], owners: list[np.ndarray], keys: list[dict], names: list[str] | None = None) -> dict:
    compared = changed = pairs = 0
    for i in range(len(frames) - 1):
        a = np.array(frames[i].convert("RGBA"))
        b = np.array(frames[i + 1].convert("RGBA"))
        if a.shape != b.shape:
            continue
        pairs += 1
        oa, ob = owners[i], owners[i + 1]
        part_names = names or list(keys[i].keys())
        same = np.zeros(max(len(part_names), 1), dtype=bool)
        for pi, n in enumerate(part_names):
            same[pi] = keys[i].get(n) == keys[i + 1].get(n)
        ok = (oa == ob) & (oa >= 0)
        ok &= same[np.clip(oa, 0, len(same) - 1)]
        diff = ((a != b).any(-1)) & ok
        compared += int(ok.sum())
        changed += int(diff.sum())
    return {"pairs": pairs, "compared_px": compared, "changed_px": changed, "share_changed": changed / max(1, compared)}
