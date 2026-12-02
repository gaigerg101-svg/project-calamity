"""Run 50 R: build Rimefang clips on the rigs (Run 49's clip49 with Run 50's rigs added) into assets/bosses/rimefang_r50/.

  python tools/r50r/clip50.py gallop [coil flight ...] [--stage]   (--stage writes tools/r50r/staged/ instead of assets/)

Rigs: every Run 49 rig (stand, leap, wall, prone, slam, rear) plus "leap50" (tools/r50r/rig_leap50, the leap drawing with jointed legs and the
synthetic far legs: tools/r50r/rig50.py). The clip json is Run 46's contract plus Run 50's optional fields: "keys" (key poses by name: the spacing
meter exempts them from the 2-tick rule, "coil*" from every hold rule), "smears" (1-tick smear drawings), "stride_px" (ground covered by one
cycle of a gait, lane T's distance-driven gait), "loop" (a cycle), "hold" (a looped range: R46Look.loop_frame), "spec" (where the poses come from).
"""
from __future__ import annotations

import json
import shutil
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / "tools/r49r"))
sys.path.insert(0, str(HERE))
import bake  # noqa: E402
import clip49  # noqa: E402

OUT = ROOT / "assets/bosses/rimefang_r50"
STAGE = HERE / "staged"
LEAP50_DIR = HERE / "rig_leap50"
LEAP50_SOCK = {"back_anchor": [124, 66], "mouth": [226, 100], "eye": [206, 80], "tail_root": [96, 64]}
LEAP50_SOCK_PART = {"back_anchor": "hips", "mouth": "head", "eye": "head", "tail_root": "t1"}
_orig_load = clip49.load_rigs


BALL_DIR = ROOT / "tools/r49r/rig_ball"
BALL_SOCK = {"back_anchor": [127, 50], "mouth": [92, 86], "eye": [100, 76], "tail_root": [150, 72]}
BALL_SOCK_PART = {"back_anchor": "core", "mouth": "head", "eye": "head", "tail_root": "tail"}


def load_rigs() -> dict[str, bake.Rig]:
    out = _orig_load()
    if (BALL_DIR / "rig.json").exists():
        bl = bake.Rig(BALL_DIR)
        bl.sock0 = BALL_SOCK
        bl.sock_part = BALL_SOCK_PART
        out["ball"] = bl
    if (LEAP50_DIR / "rig.json").exists():
        lp = bake.Rig(LEAP50_DIR)
        lp.sock0 = LEAP50_SOCK
        lp.sock_part = LEAP50_SOCK_PART
        out["leap50"] = lp
    return out


def rig_names(spec: dict, n: int) -> list[str]:
    return [spec.get("rig_of", {}).get(i, "stand") for i in range(n)]


def build(spec: dict) -> tuple[list, dict, list]:
    clip49.load_rigs = load_rigs
    try:
        frames, info, poses = clip49.build(spec, None)
    finally:
        clip49.load_rigs = _orig_load
    rigs_by_name = None
    for i, sm in spec.get("smear50", {}).items():  # a smear on a 1-tick drawing: the named parts at earlier poses, dithered pale, BEHIND the drawing
        rg = info["rigs"][i]
        if sm.get("rig"):  # a cross smear: the ghost is the OLD rig's silhouette
            rigs_by_name = rigs_by_name or load_rigs()
            rg = rigs_by_name[sm["rig"]]
            if "offsets" in spec:
                rg.offset = tuple(spec["offsets"].get(sm["rig"], (0, 0)))
        frames[i] = smear50(rg, frames[i], sm, info["shifts"][i])
    return frames, info, poses


def smear50(rg: bake.Rig, fr, sm: dict, shift: int):
    import numpy as np
    out = fr.copy()
    H, W = fr.shape[:2]
    yy, xx = np.mgrid[0:H, 0:W]
    col = np.array(list(sm.get("colour", [181, 180, 208])) + [255], np.uint8)
    froms = sm["from"]
    for k, pz in enumerate(froms):
        g = rg.render(pz, canvas=(W, H), offset=getattr(rg, "offset", (0, 0)), only=sm["parts"])
        if shift:
            g = np.roll(g, shift, axis=0)
        m = (g[..., 3] > 0) & (out[..., 3] == 0)
        gy = clip49.GROUND_Y + (88 if H == 240 else 0)
        if not sm.get("no_ground") and H in (176, 240):
            m[gy + 1:] = False  # a ghost never paints below the feet line (the old pose's own lift is not applied to it)
        dens = (k + 1) / (len(froms) + 1)
        pat = ((xx + yy) % 2 == 0) if dens >= 0.5 else ((xx % 2 == 0) & (yy % 2 == 0))
        out[m & pat] = col
    return out


def write(name: str, spec: dict, frames: list, info: dict, poses: list, tags: list[str], stage: bool = False) -> Path:
    out = STAGE if stage else OUT
    clip49.OUT = out
    extra = {k: spec[k] for k in ("keys", "smears", "stride_px", "loop", "hold", "recock", "center_above_ground") if k in spec}
    extra.update(spec.get("meta_extra", {}))  # Run 49's per-clip meta a re-timed clip keeps (the wall clips' origin / ground_y / anchor_x)
    extra["spec"] = f"tools/r50r/tracks50.py:{name}"
    extra["source"] = "rig bake of the approved drawings (tools/r50r/clip50.py, Run 50 R)"
    clip49.write(name, frames, info["holds"], spec["events"], poses, info["rigs"], shifts=info["shifts"], extra=extra, kind=spec.get("kind", "motion"), tempo=spec["tempo"])
    sys.path.insert(0, str(ROOT / "tools/r45b"))
    import numpy as np
    from PIL import Image
    import recolour_clip as RC  # noqa: E402
    a = np.array(Image.open(out / f"{name}.png").convert("RGBA"))
    for tag in tags:
        Image.fromarray(RC.recolour(a, RC.RAMPS[tag])).save(out / f"{name}_{tag}.png")
        subprocess.run([sys.executable, str(ROOT / "tools/r46a/snap_palette.py"), str(out / f"{name}_{tag}.png")], check=True, capture_output=True)
        shutil.copy(out / f"{name}.json", out / f"{name}_{tag}.json")
    return out


def main() -> None:
    import tracks50  # noqa: E402
    stage = "--stage" in sys.argv
    for name in [a for a in sys.argv[1:] if not a.startswith("--")]:
        fn, tags = tracks50.SPECS[name][:2]
        spec = fn() if callable(fn) else getattr(tracks50, fn)()
        frames, info, poses = build(spec)
        out = write(name, spec, frames, info, poses, tags, stage)
        print(name, len(frames), "drawings", info["holds"], "->", out)


if __name__ == "__main__":
    main()
