"""Run 57 lane D: compose drawings EXACTLY as the rig player does (body back + front, then the overlays at each drawing's anchors, tilt step picked
by the drawing's hull tilt), offline, from assets/bosses/wasteland/r57/*.png + data/bosses/r57_boss_rig.json. For the 3x contact sheets and the
per-tick strips (the in-game per-tick look is tools/r57d/look_d.gd).
python tools/r57d/compose57.py [--aim=-20] [--state=off] [--out=proofs/r57/d/rig/contact]"""
from __future__ import annotations

import json
import math
import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
A = ROOT / "assets/bosses/wasteland/r57"
D = json.loads((ROOT / "data/bosses/r57_boss_rig.json").read_text(encoding="utf-8"))
CW, CH = D["cell"]
OX, OY = D["origin"]
_img: dict[str, Image.Image] = {}


def img(name: str) -> Image.Image:
    if name not in _img:
        full = ROOT / "tools/r57d/src/sheets" / name  # the body sheets: the full cell sheets (the game's are packed atlases)
        _img[name] = Image.open(full if full.exists() else A / name).convert("RGBA")
    return _img[name]


def step_row(rot: float) -> int:
    steps = D["rot_steps"]
    return min(range(len(steps)), key=lambda i: abs(steps[i] - rot))


def overlay(canvas: Image.Image, key: str, sheet: str, row: int, col: int, anchor: list[int]) -> None:
    o = D[key]
    w, h = o["cell"]
    px, py = o["pivot"]
    cell = img(sheet).crop((col * w, row * h, col * w + w, row * h + h))
    canvas.alpha_composite(cell, (OX + anchor[0] - px, OY + anchor[1] - py))


def draw(pose: str, i: int, aim_deg: float = 0.0, plate: str = "off", vents: str = "off", barrel: str = "off", pod_step: int = 0,
         broken: tuple[str, ...] = (), blade_down: float | None = None) -> Image.Image:
    pd = D["poses"][pose]
    an = pd["anchors"][i]
    row = pd["row"]
    bare = "armour" in broken
    c = Image.new("RGBA", (CW, CH), (0, 0, 0, 0))
    c.alpha_composite(img("body_back_bare.png" if bare else "body_back.png").crop((i * CW, row * CH, i * CW + CW, row * CH + CH)))
    c.alpha_composite(img("body_front_bare.png" if bare else "body_front.png").crop((i * CW, row * CH, i * CW + CW, row * CH + CH)))
    r = step_row(an["rot"])
    bd = pd.get("blade", 0.0) if blade_down is None else blade_down
    if bd > 0 and not bare:
        o = D["blade"]
        w, h = o["cell"]
        px, py = o["pivot"]
        L = int(round(o["length"] * bd))
        col = ["off", "red", "gold"].index(plate)
        cell = img("blade.png").crop((col * w, r * h, col * w + w, r * h + h))
        # the blade slides down out of its slot: its LOWER L rows show, their top at the slot
        part = cell.crop((0, py + o["length"] - L, w, py + o["length"]))
        c.alpha_composite(part, (OX + an["blade_slot"][0] - px, OY + an["blade_slot"][1]))
    if not bare:
        if plate != "off":
            overlay(c, "plate", "plate.png", r, ["off", "red", "gold"].index(plate), an["plate"])
        if vents != "off":
            overlay(c, "vents", "vents.png", r, ["off", "red", "amber"].index(vents), an["vents"])
        if "pod" in broken:
            overlay(c, "pod", "pod.png", r, 4, an["pod_hinge"])
        else:
            overlay(c, "pod", "pod.png", r, pod_step, an["pod_hinge"])
        if "turret" in broken:
            overlay(c, "turret_base", "turret_base.png", r, 1, an["ring"])
        else:
            k = int(round(aim_deg / 360.0 * 32)) % 32
            overlay(c, "turret", "turret.png", ["off", "red", "gold"].index(barrel), k, an["ring"])
    return c


def contact(path: Path, scale: int = 3, **kw) -> None:
    poses = list(D["poses"].keys())
    n = max(D["poses"][p]["frames"] for p in poses)
    W = CW * n + 4 * (n + 1)
    H = (CH + 12) * len(poses) + 4
    g = Image.new("RGBA", (W, H), (44, 40, 52, 255))
    d = ImageDraw.Draw(g)
    y = 4
    for p in poses:
        for i in range(D["poses"][p]["frames"]):
            g.alpha_composite(draw(p, i, **kw), (4 + i * (CW + 4), y))
            d.line([(4 + i * (CW + 4), y + OY), (4 + i * (CW + 4) + CW - 1, y + OY)], fill=(90, 84, 100, 255))
        d.text((6, y + CH), f"{p}  holds {D['poses'][p]['holds']}", fill=(230, 230, 120, 255))
        y += CH + 12
    g.save(path.with_name(path.stem + "_1x.png"))
    if scale > 1:
        g.resize((W * scale, H * scale), Image.NEAREST).save(path.with_name(path.stem + f"_{scale}x.png"))


def main() -> None:
    opt = {a[2:].split("=")[0]: a.split("=", 1)[1] for a in sys.argv[1:] if a.startswith("--") and "=" in a}
    out = ROOT / opt.get("out", "proofs/r57/d/rig/contact")
    out.parent.mkdir(parents=True, exist_ok=True)
    contact(out, 3, aim_deg=float(opt.get("aim", "-20")))
    print("wrote", out.parent)


if __name__ == "__main__":
    main()
