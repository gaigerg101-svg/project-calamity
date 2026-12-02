"""Run 49 R: build one rig clip (or several) -> assets/bosses/rimefang_r49/<name>{,_red,_gold}.{png,json} + 3x sheet in proofs/r49/r/.
  python tools/r49r/make_clip49.py pounce [rake1 ...]"""
from __future__ import annotations

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bake  # noqa: E402
import clip49  # noqa: E402
import make_rake  # noqa: E402
import tracks49  # noqa: E402


def twins_for(name: str, tags: list[str]) -> None:
    sys.path.insert(0, str(bake.ROOT / "tools/r45b"))
    import shutil
    import subprocess
    import numpy as np
    from PIL import Image
    import recolour_clip as RC
    a = np.array(Image.open(clip49.OUT / f"{name}.png").convert("RGBA"))
    for tag in tags:
        img = RC.recolour(a, RC.RAMPS[tag])
        Image.fromarray(img).save(clip49.OUT / f"{name}_{tag}.png")
        subprocess.run([sys.executable, str(bake.ROOT / "tools/r46a/snap_palette.py"), str(clip49.OUT / f"{name}_{tag}.png")], check=True, capture_output=True)
        shutil.copy(clip49.OUT / f"{name}.json", clip49.OUT / f"{name}_{tag}.json")


STAGE = bake.ROOT / "tools/r49r/staged"  # clips the lead has not looked at yet: NOT in assets/bosses/rimefang_r49/ (the reader would pick them up when the row is ON)


def main() -> None:
    rig = bake.Rig()
    ship = "--ship" in sys.argv
    names = [a for a in sys.argv[1:] if not a.startswith("--")] or ["pounce"]
    clip49.OUT = bake.ROOT / "assets/bosses/rimefang_r49" if ship else STAGE
    for name in names:
        fn, tags, extra = tracks49.SPECS[name]
        spec = getattr(tracks49, fn)()
        frames, info, poses = clip49.build(spec, rig)
        clip49.write(name, frames, info["holds"], spec["events"], poses, info["rigs"], shifts=info["shifts"], extra=extra or None, tempo=spec["tempo"], kind=spec.get("kind", "motion"))
        twins_for(name, tags)
        make_rake.sheet(frames, info["holds"], make_rake.PROOF / f"{name}_sheet3x.png")
        print(name, len(frames), "drawings", info["holds"], spec["events"])


if __name__ == "__main__":
    main()
