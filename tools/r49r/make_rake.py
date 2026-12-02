"""Run 49 R: build the rig rake -> assets/bosses/rimefang_r49/rake1{,_red,_gold}.* and the sheets (3x all drawings; 1x strip at game speed beside Run 47's)."""
from __future__ import annotations

import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bake  # noqa: E402
import clip49  # noqa: E402
import tracks49  # noqa: E402

ROOT = bake.ROOT
PROOF = ROOT / "proofs/r49/r"


def sheet(frames: list[np.ndarray], holds: list[int], path: Path, k: int = 3, cols: int = 4, crop=(20, 20, 236, 160)) -> None:
    x0, y0, x1, y1 = crop
    w, h = (x1 - x0) * k, (y1 - y0) * k
    rows = (len(frames) + cols - 1) // cols
    im = Image.new("RGB", (cols * w, rows * h), (80, 96, 122))
    d = ImageDraw.Draw(im)
    for i, f in enumerate(frames):
        t = Image.fromarray(f).crop(crop).resize((w, h), Image.NEAREST)
        x, y = (i % cols) * w, (i // cols) * h
        im.paste(t, (x, y), t)
        d.text((x + 4, y + 4), f"{i} hold {holds[i]}", fill=(255, 255, 0))
    im.save(path)


def main() -> None:
    PROOF.mkdir(parents=True, exist_ok=True)
    rig = bake.Rig()
    spec = tracks49.rake_spec()
    frames, info, poses = clip49.build(spec, rig)
    clip49.write("rake1", frames, info["holds"], spec["events"], poses, rig, extra={"recock": [4, 7]}, tempo=spec["tempo"])
    clip49.twins("rake1")
    sheet(frames, info["holds"], PROOF / "rake1_sheet3x.png")
    print("rake1", len(frames), "drawings", info["holds"], spec["events"])


if __name__ == "__main__":
    main()
