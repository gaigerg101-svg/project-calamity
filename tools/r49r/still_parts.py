"""Run 49 R: the still-part check (REDTEAM 12; the bar for the rig method). For every pair of NEIGHBOURING drawings of a rig clip, a part whose world
transform did not change must keep IDENTICAL pixels (target: 0 changed pixels). Boil (tools/r46a/boil.py aligns one global shift, so a big honest swing
counts as change) is reported beside it, never as a pass bar.

  python tools/r49r/still_parts.py [clip ...]      (default: every clip in tracks49.SPECS; rebuilds each clip's poses, bakes with owner maps)
  python tools/r49r/still_parts.py --table         a markdown table for every shipped rig clip (clip, pairs, unchanged-part px compared, changed)

A pair counts only when both drawings come from the SAME rig (a crossing to a second drawing's parts is a cut by parts, listed as `crossings`); the feet-line lift the
clip builder applied is applied to the owner maps too. The smear / crescent (an effect painted over the body) is left out of the comparison.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bake  # noqa: E402
import clip49  # noqa: E402

ROOT = bake.ROOT


def check(spec: dict) -> dict:
    spec = {k: v for k, v in spec.items() if k not in ("arc", "smear")}
    frames, info, poses = clip49.build(spec, None)
    owners, worlds = [], []
    canvas = tuple(spec["canvas"]) if "canvas" in spec else None
    for i, (pose, rg) in enumerate(zip(poses, info["rigs"])):
        _, own = rg.render(pose, canvas=canvas, offset=getattr(rg, "offset", (0, 0)), owner=True)
        s = -info["shifts"][i]
        if s > 0:
            own = np.roll(own, -s, axis=0)
            own[-s:] = -1
        owners.append(own)
        worlds.append(rg.worlds(pose))
    changed = compared = still_vis = vis = crossings = 0
    for i in range(len(frames) - 1):
        if info["rigs"][i] is not info["rigs"][i + 1]:
            crossings += 1
            continue
        same = np.array([np.allclose(worlds[i][p], worlds[i + 1][p], atol=1e-6) for p in range(len(info["rigs"][i].parts))])
        # undo the feet-line lift of the neighbour (a whole-frame move by the clip builder is not a change of the part)
        rel = info["shifts"][i + 1] - info["shifts"][i]
        nxt, own2 = frames[i + 1], owners[i + 1]
        if rel:
            nxt, own2 = np.roll(nxt, -rel, axis=0), np.roll(own2, -rel, axis=0)
            if rel > 0:
                nxt[-rel:] = 0
                own2[-rel:] = -1
            else:
                nxt[:-rel] = 0
                own2[:-rel] = -1
        ok = (owners[i] == own2) & (owners[i] >= 0)
        ok &= same[np.clip(owners[i], 0, None)]
        diff = (frames[i] != nxt).any(-1) & ok
        changed += int(diff.sum())
        compared += int(ok.sum())
        vis += int((frames[i][..., 3] > 0).sum())
        still_vis += int(ok.sum())
    return {"pairs": len(frames) - 1, "crossings": crossings, "compared_px": compared, "changed_px": changed, "still_share": still_vis / max(1, vis)}


def boil(path_json: Path) -> float:
    d = json.loads(path_json.read_text())
    cw = d["cell"][0]
    a = np.array(Image.open(path_json.with_suffix(".png")).convert("RGBA"))
    fr = [a[:, i * cw:(i + 1) * cw] for i in range(d["frames"])]

    def change(x: np.ndarray, y: np.ndarray) -> float:
        best = 1.0
        for dy in range(-4, 5):
            for dx in range(-4, 5):
                bb = np.roll(np.roll(y, dy, 0), dx, 1)
                both = (x[..., 3] > 0) & (bb[..., 3] > 0)
                if both.sum() < 100:
                    continue
                ch = (np.abs(x[..., :3].astype(int) - bb[..., :3].astype(int)).sum(-1) > 0) & both
                best = min(best, ch.sum() / both.sum())
        return best

    return float(np.median([change(x, y) for x, y in zip(fr, fr[1:])]))


def main() -> None:
    import tracks49
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    names = args or [n for n in tracks49.SPECS]
    table = "--table" in sys.argv
    if table:
        print("| clip | pairs | crossings (cut by parts) | unchanged-part px compared | changed (target 0) |\n|---|---|---|---|---|")
    for n in names:
        fn = tracks49.SPECS[n][0]
        r = check(getattr(tracks49, fn)())
        if table:
            print(f"| {n} | {r['pairs']} | {r['crossings']} | {r['compared_px']} | {r['changed_px']} |")
        else:
            print(f"{n}: {r['pairs']} pairs ({r['crossings']} crossings), {r['compared_px']} px of unchanged parts compared, {r['changed_px']} changed (target 0); "
                  f"{100 * r['still_share']:.0f} % of visible pixels from an unchanged part")


if __name__ == "__main__":
    main()
