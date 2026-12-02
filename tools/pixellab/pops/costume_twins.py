#!/usr/bin/env python3
"""costume_twins: carries the costume repair of a clip onto its twins (the same drawings with the blade re-aimed offline: hit 2 -> hit 2 up-forward,
hit 1 -> hit 1 up-forward and the air hit, the pogo -> the straight-down pogo, the air hit's recovery -> the aimed air hits' recovery). Run 10 lane A.

    python -I tools/pixellab/pops/costume_twins.py
A twin drawing is paired with the base drawing that has the same source frame; every twin pixel that still equals the base's OLD pixel there
takes the base's NEW colour (the re-aimed blade's inpaint stays as it is). Writes the twins into assets/wip/hero_pixellab/r10/costume/strips/.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import clip_measure as cm  # noqa: E402

BASE = cm.ROOT / "assets" / "wip" / "hero_pixellab" / "r10" / "costume"
TWINS = {"sword_hit2": ["sword_hit2_upfwd"], "sword_hit1": ["sword_hit1_upfwd", "sword_air"], "sword_down": ["sword_down_down"],
         "sword_air_air": ["sword_air_upfwd", "sword_air_downfwd"]}


def cells(path: Path, info: dict) -> list[np.ndarray]:
    a = np.array(Image.open(path).convert("RGBA"))
    cw, ch = info["cell"]
    return [a[:ch, i * cw:(i + 1) * cw] for i in range(a.shape[1] // cw)]


def main() -> int:
    ic = cm.idle_colours()
    for base, twins in TWINS.items():
        bi = json.loads((cm.CLIPS / f"{base}.json").read_text(encoding="utf-8"))
        orig_p = BASE / "orig" / f"{base}.png"
        old = cells(orig_p if orig_p.exists() else cm.STRIPS / f"{base}.png", bi)
        new = cells(BASE / "strips" / f"{base}.png", bi)
        bsrc = [d.get("src") for d in bi["drawings"]]
        for tw in twins:
            ti = json.loads((cm.CLIPS / f"{tw}.json").read_text(encoding="utf-8"))
            if ti["cell"] != bi["cell"] or ti["anchor"] != bi["anchor"]:
                print("skip", tw, "(other cell)")
                continue
            strip = np.array(Image.open(cm.STRIPS / f"{tw}.png").convert("RGBA"))
            cw, ch = ti["cell"]
            for i, d in enumerate(ti["drawings"]):
                if d.get("src") not in bsrc:
                    continue
                j = bsrc.index(d.get("src"))
                t = strip[:ch, i * cw:(i + 1) * cw]
                same = (t == old[j]).all(-1) & (t[..., 3] > 127)
                changed = same & (new[j][..., 3] > 127)
                before = cm.measure(t.copy(), tuple(ti["anchor"]), ic)
                t[changed] = new[j][changed]
                after = cm.measure(t, tuple(ti["anchor"]), ic)
                share = same.sum() / max((t[..., 3] > 127).sum(), 1)
                print(f"{tw} d{i} <- {base} d{j}: {share:.0%} shared, leather {before['leather']}->{after['leather']} trim {before['trim']}->{after['trim']}")
            Image.fromarray(strip).save(BASE / "strips" / f"{tw}.png")
    return 0


if __name__ == "__main__":
    sys.exit(main())
