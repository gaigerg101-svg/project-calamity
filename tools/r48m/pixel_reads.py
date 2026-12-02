"""Run 48 M: the two pixel reads of tests/r17_b_hall_test.gd (hard alpha; no black membrane > 40 night pixels with 3+ night neighbours) in Python,
on the drawing each contract clip plays: r15's sheet below the extension's base, the extension's own sheet at or above it (its own columns).
python tools/r48m/pixel_reads.py  -> per-drawing failures, a summary line; exit 1 on any failure."""
import json, re, sys
from pathlib import Path
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(Path(__file__).parent))
from keyticks import contract  # noqa: E402


def main() -> int:
    r15 = json.loads((ROOT / "assets/bosses/desire_r15/desire.json").read_text(encoding="utf-8"))
    ext = json.loads((ROOT / "assets/bosses/desire_r47/desire_r47.json").read_text(encoding="utf-8"))
    im15 = np.array(Image.open(ROOT / "assets/bosses/desire_r15/desire.png").convert("RGBA"))
    imx = np.array(Image.open(ROOT / "assets/bosses/desire_r47/desire_r47.png").convert("RGBA"))
    cw, ch = r15.get("cell", [160, 128])
    cols15 = int(r15.get("atlas_cols", 16))
    base, colsx = int(ext["base"]), int(ext["atlas_cols"])
    anims = dict(r15["animations"])
    for k, v in ext["animations"].items():
        anims[k] = v
    night = np.array([26, 21, 38])
    soft = 0
    bad = 0
    done = set()
    for clip in contract():
        for idx in anims.get(clip, {}).get("tick_to_frame", []):
            if idx in done:
                continue
            done.add(idx)
            if idx >= base:
                j = idx - base
                cell = imx[(j // colsx) * ch:(j // colsx + 1) * ch, (j % colsx) * cw:(j % colsx + 1) * cw]
            else:
                cell = im15[(idx // cols15) * ch:(idx // cols15 + 1) * ch, (idx % cols15) * cw:(idx % cols15 + 1) * cw]
            a = cell[:, :, 3]
            soft += int(((a != 0) & (a != 255)).sum())
            n = np.all(cell[:, :, :3] == night, axis=2)  # is_equal_approx on 8-bit colours == exact here
            k = np.zeros_like(n, dtype=int)
            k[1:-1, 1:-1] = n[1:-1, 2:].astype(int) + n[1:-1, :-2] + n[2:, 1:-1] + n[:-2, 1:-1]
            inner = int((n[1:-1, 1:-1] & (k[1:-1, 1:-1] >= 3)).sum())
            if inner > 40:
                bad += 1
                print(f"membrane {clip} drawing {idx} ({'ext' if idx >= base else 'r15'}): {inner} night pixels")
    print(f"drawings read {len(done)} (ext {sum(1 for i in done if i >= base)}), soft alpha {soft}, membrane fails {bad}")
    return 1 if soft or bad else 0


if __name__ == "__main__":
    sys.exit(main())
