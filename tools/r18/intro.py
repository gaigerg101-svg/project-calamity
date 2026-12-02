#!/usr/bin/env python3
"""Run 18 lane C: original backdrops for the two spaces before the Hall (GG's spots 03 and 04), composed from the kit; no mock-up is read.

  art/arenas/opening/sky.png   640 x 663  the opening fall: a storm night over the academy. At the top the academy's towers on the
                                          god's spine (the kit's tower, bell tower, buttress, the far castle), dim; below, the spine
                                          going down into the sea of cloud. The room drifts it up as he falls (IntroBackdrop, 6%).
  art/arenas/landing/far.png   960 x 360  the landing room's far wall at 50%: a statue arcade of the academy (the kit's arches with the
                                          aisle's dim lancets behind them, saints in niches between), low contrast, the floor line at y 320.

    python tools/r18/intro.py
"""
from __future__ import annotations

import math
import random
import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import kit  # noqa: E402
import sky  # noqa: E402
from kit import Canvas, c  # noqa: E402

ROOT = kit.ROOT
FAR = ["gate_01", "yard_01", "yard_01", "yard_02", "dream_02", "yard_03"]
WARM = ["yard_03", "ichor_1"]


def opening() -> Canvas:
    W, H = 640, 663
    cv = Canvas(W, H)
    grad = ["gate_01", "yard_01", "yard_02", "dream_01", "yard_03"]
    for y in range(H):
        v = (y / H) ** 1.2
        for x in range(W):
            cv.put(x, y, kit.ramp_at(grad, v, x, y))
    # the god's spine, a pillar under the academy, going down into the cloud
    sx = 230
    for y in range(150, H):
        k = (y - 150) / (H - 150)
        half = int(46 + 30 * k + 6 * math.sin(y / 23.0))
        for x in range(sx - half, sx + half):
            u = (x - (sx - half)) / (2 * half)
            ring = (y % 38) < 3
            v = 0.15 + 0.35 * u + (0.15 if ring else 0.0)
            cv.put(x, y, kit.ramp_at(["gate_01", "yard_01", "gate_02", "yard_02", "gate_03"], v, x, y))
        cv.put(sx - half, y, c("ink"))
    # the crag the academy stands on (no tower ends in a straight edge in the air): the underside of a PixelLab floating rock (text only,
    # pl_crag2, cut below its flat top: no peaks, no trees), four times side by side and flipped, the spine coming out of their points
    # Run 19 C (GG's 01_title / 03: "the island's underside is a muddy mass of dark spikes"): a PixelLab text-only underside with READABLE
    # strata (pl19_island_under_1: layered stone, broken foundations, hanging roots), snapped keeping its own hues, dimmed for the distance,
    # five overlapping copies (alternately mirrored, at slightly different depths) under the academy
    base = kit.load_piece("pl_crag2").crop((0, 64, 200, 160))
    base = kit.recolour(base, ["ink", "ink", "gate_01", "yard_01", "gate_02", "yard_02"], lo=0.03, hi=0.97)
    for k, (x, y) in enumerate(((-50, 244), (60, 238), (150, 250), (250, 240))):
        cv.paste(base if k % 2 == 0 else base.transpose(Image.FLIP_LEFT_RIGHT), x, y)
    under = kit.snap(kit.load_piece("pl19_island_under_1").crop((19, 14, 109, 50)), gain=0.5, gamma=1.1)
    for k, x in enumerate(range(-40, 360, 56)):
        y = 232 + (k * 5) % 9
        cv.paste(under if k % 2 == 0 else under.transpose(Image.FLIP_LEFT_RIGHT), x, y)
    # the academy on top: towers and a bell tower, the castle silhouette behind
    tower = kit.recolour(kit.load_piece("pl_towerface"), FAR, lo=0.03, hi=0.97, keep_warm=WARM)
    bell = kit.recolour(kit.load_piece("pl_belltower"), FAR, lo=0.03, hi=0.97, keep_warm=WARM)
    butt = kit.recolour(kit.load_piece("pl_buttress"), FAR, lo=0.03, hi=0.97)
    cv.paste(butt, sx - 150, 20)
    cv.paste(bell, sx - 40, -30)
    cv.paste(tower, sx + 50, 10)
    cv.paste(tower.transpose(Image.FLIP_LEFT_RIGHT), sx - 210, 40)
    # storm clouds: the same PixelLab cloud pieces as the finale's sky (sky._pc), the storm stage, at three depths
    for name, x, y, k in (("pl_cloud_bank", -60, 60, 0.85), ("pl_cloud_tower", 380, 20, 0.85), ("pl_cloud_storm", 90, 250, 0.95),
                          ("pl_cloud_puff", 470, 300, 0.9), ("pl_cloud_bank", 300, 430, 1.0), ("pl_cloud_tower", -40, 470, 0.9)):
        cv.paste(sky._pc(name, 0, k), x, y)
    # the sea of cloud at the bottom: the sea piece in offset rows
    for r in range(4):
        sea = sky._pc("pl_cloud_sea", 0, 1.0 - r * 0.1)
        off = (r * 137) % 400
        for x in range(-off, W, 400):
            cv.paste(sea, x, 585 + r * 22)
    return cv


def landing() -> Canvas:
    W, H = 960, 360
    FL = 320
    cv = Canvas(W, H, c("gate_01"))
    kit.ashlar(cv, 0, 0, W, H, ["gate_01", "yard_01", "yard_01", "gate_02"], course=12, seed=91, base=1, quiet=True)
    vault = kit.snap(kit.load_piece("pl_vault"), gain=0.62, gamma=1.1)  # RICH: the pieces keep their own hues (kit.snap), dimmer than the Hall
    for x in range(-60, W, 320):
        cv.paste(vault, x, -40)
    vb = -40 + vault.height  # the vault's springing line: a moulded cornice runs along it (no straight cut under the vault)
    cv.rect(0, vb - 2, W, 1, c("gate_02"))
    cv.rect(0, vb - 1, W, 2, c("yard_02"))
    cv.rect(0, vb + 1, W, 2, c("ink"))
    for x in range(0, W, 8):
        cv.rect(x, vb + 3, 4, 2, c("gate_01"))  # dentils
    arch = kit.clear_region(kit.load_piece("pl_arch", keep_largest=True), [(100, 120), (100, 60), (100, 170)], tol=0.08)
    arch = kit.snap(arch, gain=0.8, gamma=1.05).crop((40, 0, 160, 189))
    lan = kit.lancet(26, 110, ["bt_02", "bt_03", "dream_02", "yard_03"], ["gate_01", "yard_01", "dream_01"], seed=5, mullions=0, lit=0.4, rose=False)
    statue = kit.snap(kit.load_piece("pl_statue"), gain=0.6, gamma=1.1)  # dim: the far wall stays behind the fighters
    cand = kit.snap(kit.load_piece("pl_candelabra"), gain=0.65)
    for k, x in enumerate(range(20, W, 160)):
        # the aisle seen through the arch: darker, a dim lancet
        for y in range(FL - 180, FL):
            for xx in range(x + 12, x + 108):
                cv.put(xx, y, c("ink") if (xx + y) % 3 else c("gate_01"))
        cv.paste(lan, x + 47, FL - 160)
        cv.paste(arch, x, FL - 189)
        if k % 2 == 1:  # a saint in a niche on the pier between this arch and the last
            cv.paste(statue.crop((9, 3, 52, 173)), x - 33, FL - 175)
        else:  # an iron candelabra on the pier between the others
            cv.paste(cand, x - 12 - cand.width // 2, FL - cand.height)
    cv.rect(0, FL, W, H - FL, c("ink"))
    return cv


def main() -> None:
    for path, fn, used in ((ROOT / "art/arenas/opening/sky.png", opening, ["pl_towerface", "pl_belltower", "pl_buttress", "pl_crag2", "pl19_island_under_1", "code: sky, spine, clouds"]),
                           (ROOT / "art/arenas/landing/far.png", landing, ["pl_vault", "pl_arch", "pl_statue", "pl_candelabra", "kit.lancet", "kit.ashlar"])):
        fn().save(path)
        kit.record(path, "tools/r18/intro.py", used)
        print("wrote", path)


if __name__ == "__main__":
    main()
