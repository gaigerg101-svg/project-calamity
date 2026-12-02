"""Run 28 lane F: the Rot Crow's sheet (assets/enemies/forest/rot_crow/rot_crow.png + .json, EnemyArt).

Sources (assets/wip/r28f/rot_crow/): the perched body (PixelLab pro_from_style, candidate c12) and two img2img poses from it (dive, fly),
whose colours drifted (a glossy black crow): every pixel of a pose is re-coloured onto the perched crow's own ramp by luminance rank, so
the three read as one bird. Clips are rig bakes (tools/rig/rig_bake.py: RotSprite rotation, palette snap) of those three drawings:
idle (perched, breathing), tell (it crouches and leans down the line), dive (the dive drawing, a 1 px shudder), stuck (the dive drawing
driven into the floor), fly (fly / perched: the wings beat), hurt (the drawn squash), death (it topples off and folds).

    python tools/r28/f_crow_build.py
"""
import json
import subprocess
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
WIP = ROOT / "assets/wip/r28f/rot_crow"
OUT = ROOT / "assets/enemies/forest/rot_crow"
GROUND = 63


def ramp_recolour(src: Path, ref: Path, out: Path, flip: bool = False) -> None:
    ref_im = np.array(Image.open(ref).convert("RGBA"))
    cols = ref_im[ref_im[..., 3] > 0][:, :3]
    uniq = np.unique(cols, axis=0)
    lum = uniq @ np.array([0.299, 0.587, 0.114])
    order = uniq[np.argsort(lum)]
    img = Image.open(src).convert("RGBA")
    if flip:
        img = img.transpose(Image.FLIP_LEFT_RIGHT)  # offline, before any rig: the dive came back facing left
    im = np.array(img)
    a = im[..., 3] > 128
    l2 = im[..., :3] @ np.array([0.299, 0.587, 0.114])
    vals = l2[a]
    ranks = np.searchsorted(np.sort(vals), vals) / max(len(vals) - 1, 1)  # luminance rank 0..1 in the pose
    idx = np.clip((ranks * (len(order) - 1)).round().astype(int), 0, len(order) - 1)
    res = np.zeros_like(im)
    res[a, :3] = order[idx]
    res[a, 3] = 255
    Image.fromarray(res).save(out)


def bake(name: str, source: str, frames: list[dict], ground: int | None = GROUND) -> list[np.ndarray]:
    work = WIP / "rig" / name
    work.mkdir(parents=True, exist_ok=True)
    rig = {"source": source, "parts": [{"name": "body", "poly": None, "pivot": [32, 44], "parent": None, "z": 0}],
           "frames": [{"body": f} for f in frames]}
    if ground is not None:
        rig["ground"] = ground
    (work / "rig.json").write_text(json.dumps(rig), encoding="utf-8")
    subprocess.run([sys.executable, str(ROOT / "tools/rig/rig_bake.py"), str(work / "rig.json"), str(work)], check=True, cwd=ROOT,
                   capture_output=True)
    return [np.array(Image.open(work / f"rig_{i:02d}.png").convert("RGBA")) for i in range(len(frames))]


def k(rot: float = 0.0, dx: float = 0.0, dy: float = 0.0) -> dict:
    return {"rot": rot, "dx": dx, "dy": dy}


def main() -> None:
    perched = "assets/wip/r28f/rot_crow/src/crow_c12.png"
    ramp_recolour(WIP / "takes/dive.png", ROOT / perched, WIP / "src/dive_ramp.png", True)
    ramp_recolour(WIP / "takes/fly.png", ROOT / perched, WIP / "src/fly_ramp.png")
    dive = "assets/wip/r28f/rot_crow/src/dive_ramp.png"
    fly = "assets/wip/r28f/rot_crow/src/fly_ramp.png"
    clips: dict[str, tuple[list[np.ndarray], int, bool]] = {}
    clips["idle"] = (bake("idle", perched, [k(), k(dy=-1), k(dy=-1), k()]), 5, True)
    clips["tell"] = (bake("tell", perched, [k(rot=4, dy=1), k(rot=8, dy=1), k(rot=12, dy=2), k(rot=16, dy=2), k(rot=20, dy=3), k(rot=22, dy=3)]), 10, False)
    clips["dive"] = (bake("dive", dive, [k(), k(dx=1)], None), 8, True)
    clips["stuck"] = (bake("stuck", dive, [k(rot=18), k(rot=16, dy=-1)]), 6, True)
    clips["fly"] = (bake("fly", fly, [k(), k(dy=1)], None) + bake("fly2", perched, [k(rot=-8)], None), 10, True)
    sq = bake("hurt", perched, [k(dy=2), k()])
    clips["hurt"] = (sq, 12, False)
    clips["death"] = (bake("death", perched, [k(rot=10), k(rot=25), k(rot=45), k(rot=70), k(rot=85)]), 10, False)
    names = list(clips.keys())
    cols = max(len(v[0]) for v in clips.values())
    cell = (64, 64)
    sheet = np.zeros((cell[1] * len(names), cell[0] * cols, 4), dtype=np.uint8)
    meta = {"cell": list(cell), "anchor": [32, GROUND + 1], "clips": {}, "_about": "Run 28 lane F: the Rot Crow, tools/r28/f_crow_build.py"}
    for r, n in enumerate(names):
        frs, fps, loop = clips[n]
        for c, im in enumerate(frs):
            sheet[r * 64:(r + 1) * 64, c * 64:(c + 1) * 64] = im
        meta["clips"][n] = {"row": r, "frames": len(frs), "fps": fps, "loop": loop}
    OUT.mkdir(parents=True, exist_ok=True)
    Image.fromarray(sheet).save(OUT / "rot_crow.png")
    (OUT / "rot_crow.json").write_text(json.dumps(meta, indent=1), encoding="utf-8")
    bg = Image.new("RGBA", (sheet.shape[1], sheet.shape[0]), (20, 52, 60, 255))
    bg.alpha_composite(Image.fromarray(sheet))
    bg.convert("RGB").resize((sheet.shape[1] * 3, sheet.shape[0] * 3), Image.NEAREST).save(WIP / "sheet_3x.png")
    print("rot_crow", {n: len(clips[n][0]) for n in names})


if __name__ == "__main__":
    main()
