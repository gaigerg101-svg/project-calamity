#!/usr/bin/env python3
"""Run 20 lead (GG live 11:03, R12: "the top of this sprite looks cut off and it's poorly textured above"): the academy's west front goes on
up above the portal: a PixelLab TEXT-ONLY piece (pl20_facade_top: the gable with its rose and the two tower bases rising out of the frame)
set behind the Run 19 portal layer, centred on the doorway, its base under the crenellation line. The rose's gold glass is turned to a dim
ember (gold = parry only), then everything snapped to art/palette.json. Writes art/arenas/entrance/doors/20_portal.png (Run 19's in
_to_delete/r20_lead_old/).

    python tools/r20/entrance_top.py
"""
import colorsys
import shutil
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "r18"))
import kit  # noqa: E402

P = ROOT / "art/arenas/entrance/doors/20_portal.png"
BAK = ROOT / "_to_delete/r20_lead_old/entrance_20_portal.png"


def ember(im: Image.Image) -> Image.Image:
    a = np.asarray(im.convert("RGBA")).copy()
    for y in range(a.shape[0]):
        for x in range(a.shape[1]):
            r, g, b, al = (int(v) for v in a[y, x])
            if not al:
                continue
            hh, ss, vv = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
            if 20 / 360 <= hh <= 62 / 360 and ss > 0.25 and vv > 0.35:
                nr, ng, nb = colorsys.hsv_to_rgb(16 / 360, 0.62, vv * 0.72)
                a[y, x, :3] = (int(nr * 255), int(ng * 255), int(nb * 255))
    return Image.fromarray(a, "RGBA")


def main() -> None:
    BAK.parent.mkdir(parents=True, exist_ok=True)
    if not BAK.exists():
        shutil.copy(P, BAK)
    portal = Image.open(BAK).convert("RGBA")
    top = kit.snap(ember(Image.open(ROOT / "art/kit/src/pl20_facade_top.png").convert("RGBA")))
    out = Image.new("RGBA", portal.size, (0, 0, 0, 0))
    out.alpha_composite(top, (320 - top.width // 2, 104 + 10 - top.height))  # its base hidden under the crenellation line (y ~104)
    out.alpha_composite(portal)
    a = np.asarray(out).copy()
    # the side walls were a flat fill with drawn joints: their two commonest colours become coursed ashlar (kit.ashlar, cool, quiet);
    # the pilasters, the slit windows and the crenellations keep their own pixels
    ash = kit.Canvas(640, 360)
    kit.ashlar(ash, 0, 96, 640, 210, ["gate_01", "gate_02", "yard_02", "gate_03", "dream_02"], course=12, seed=2020, base=2, quiet=True)
    ash_a = np.asarray(ash.im)
    for x0, x1 in ((0, 152), (488, 640)):
        reg = a[100:300, x0:x1, :3].reshape(-1, 3)
        vals, counts = np.unique(reg, axis=0, return_counts=True)
        common = [tuple(int(v) for v in vals[i]) for i in np.argsort(-counts)[:2]]
        for y in range(100, 300):
            for x in range(x0, x1):
                if tuple(int(v) for v in a[y, x, :3]) in common and ash_a[y, x, 3]:
                    a[y, x] = ash_a[y, x]
    # the doorway (x 292..349, y 172..301, a pointed arch) cut clear: lane C's leaves open onto the nave layer behind it
    for y in range(172, 302):
        half = 28.5 if y >= 204 else 28.5 * max(0.0, 1.0 - ((204 - y) / 32.0) ** 1.6)
        for x in range(292, 350):
            if abs(x + 0.5 - 320.5) <= half:
                a[y, x, 3] = 0
    a[..., 3] = np.where(a[..., 3] >= 128, 255, 0)
    Image.fromarray(a, "RGBA").save(P)
    kit.record(P, "tools/r19/entrance_world.py + tools/r20/entrance_top.py", ["pl19_portal", "pl20_facade_top"])
    print("wrote", P.relative_to(ROOT))


if __name__ == "__main__":
    main()
