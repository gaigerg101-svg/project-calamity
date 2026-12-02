"""Run 28 lane F: the Hanging Husk's sheet (assets/enemies/forest/hanging_husk/hanging_husk.png + .json, EnemyArt), from one PixelLab
drawing (pro_from_style candidate c0: a ribbed sac on a root, a drip at its tip), rig-baked (tools/rig/rig_bake.py):
idle (hanging, a slow sway, no drip), tell (a wider sway; the crimson drip shows only in the last two drawings), fall (the sac alone, the
root snapped off), burst (it lies on its side), crawl (the lying sac creeping), hurt (the drawn squash), death (it sinks flat).
Its anchor is the sac's bottom: hanging, its position is where the sac ends; lying, the floor.

    python tools/r28/f_husk_build.py
"""
import json
import subprocess
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
WIP = ROOT / "assets/wip/r28f/husk"
OUT = ROOT / "assets/enemies/forest/hanging_husk"
GROUND = 60


def is_drip(px: np.ndarray) -> np.ndarray:
    r, g, b = px[..., 0].astype(int), px[..., 1].astype(int), px[..., 2].astype(int)
    return (r > g + 30) & (r > b + 10)


def prep() -> tuple[str, str, str]:
    im = np.array(Image.open(WIP / "src/husk_c0.png").convert("RGBA"))
    a = im[..., 3] > 0
    drip = a & is_drip(im)
    nodrip = im.copy()
    nodrip[drip] = 0
    rows = np.where(a.any(axis=1))[0]
    widths = [(y, int(a[y].sum())) for y in rows]
    top_sac = next(y for y, w in widths if w >= 8)  # the first row wide enough to be the sac, not the root
    sac = im.copy()
    sac[:top_sac] = 0  # the root snapped off
    sac_nodrip = sac.copy()
    sac_nodrip[drip] = 0
    paths = []
    for name, arr in (("hang_nodrip", nodrip), ("hang_drip", im), ("sac", sac_nodrip)):
        p = WIP / f"src/{name}.png"
        Image.fromarray(arr).save(p)
        paths.append(str(p.relative_to(ROOT)).replace("\\", "/"))
    return paths[0], paths[1], paths[2]


def bake(name: str, source: str, frames: list[dict], pivot: list[int], ground: int | None = GROUND) -> list[np.ndarray]:
    work = WIP / "rig" / name
    work.mkdir(parents=True, exist_ok=True)
    rig = {"source": source, "parts": [{"name": "body", "poly": None, "pivot": pivot, "parent": None, "z": 0}], "frames": [{"body": f} for f in frames]}
    if ground is not None:
        rig["ground"] = ground
    (work / "rig.json").write_text(json.dumps(rig), encoding="utf-8")
    subprocess.run([sys.executable, str(ROOT / "tools/rig/rig_bake.py"), str(work / "rig.json"), str(work)], check=True, cwd=ROOT, capture_output=True)
    return [np.array(Image.open(work / f"rig_{i:02d}.png").convert("RGBA")) for i in range(len(frames))]


def k(rot: float = 0.0, dx: float = 0.0, dy: float = 0.0) -> dict:
    return {"rot": rot, "dx": dx, "dy": dy}


def main() -> None:
    hang, hang_drip, sac = prep()
    top = [32, 0]  # the root's top: the sway pivot
    mid = [32, 46]
    clips: dict[str, tuple[list[np.ndarray], int, bool]] = {}
    clips["idle"] = (bake("idle", hang, [k(-2), k(), k(2), k()], top), 4, True)
    tell = bake("tell", hang, [k(-4), k(4), k(-6), k(6)], top) + bake("tell_d", hang_drip, [k(-6), k(6)], top)
    clips["tell"] = (tell, 10, False)
    clips["fall"] = (bake("fall", sac, [k(), k(rot=4)], mid), 8, True)
    clips["burst"] = (bake("burst", sac, [k(rot=84), k(rot=80)], mid), 6, True)
    clips["crawl"] = (bake("crawl", sac, [k(rot=84), k(rot=84, dx=1)], mid), 6, True)
    clips["hurt"] = (bake("hurt", hang, [k(dy=2), k()], top), 12, False)
    clips["death"] = (bake("death", sac, [k(rot=86), k(rot=88, dy=2), k(rot=90, dy=4), k(rot=90, dy=6)], mid, None), 8, False)
    names = list(clips.keys())
    cols = max(len(v[0]) for v in clips.values())
    sheet = np.zeros((64 * len(names), 64 * cols, 4), dtype=np.uint8)
    meta = {"cell": [64, 64], "anchor": [32, GROUND + 1], "clips": {}, "_about": "Run 28 lane F: the Hanging Husk, tools/r28/f_husk_build.py"}
    for r, n in enumerate(names):
        frs, fps, loop = clips[n]
        for c, im in enumerate(frs):
            sheet[r * 64:(r + 1) * 64, c * 64:(c + 1) * 64] = im
        meta["clips"][n] = {"row": r, "frames": len(frs), "fps": fps, "loop": loop}
    OUT.mkdir(parents=True, exist_ok=True)
    Image.fromarray(sheet).save(OUT / "hanging_husk.png")
    (OUT / "hanging_husk.json").write_text(json.dumps(meta, indent=1), encoding="utf-8")
    bg = Image.new("RGBA", (sheet.shape[1], sheet.shape[0]), (20, 52, 60, 255))
    bg.alpha_composite(Image.fromarray(sheet))
    bg.convert("RGB").resize((sheet.shape[1] * 3, sheet.shape[0] * 3), Image.NEAREST).save(WIP / "sheet_3x.png")
    print("husk", {n: len(clips[n][0]) for n in names})


if __name__ == "__main__":
    main()
