"""Run 38 W: the audit's stills. Walks a Snow piece's own route data (data/snow/<piece>.json `route`, `ground`) and puts the hero at a spot every ~STEP px of the
route (and at every vertical landing), one 1x still each through W's probe (rooms/snow/_build/snow_probe.gd --at). Sheets: 2 stills per row at 1x.
  CALAMITY_RUN_DIR=r38 CALAMITY_GODOT_SLOT='Local\\CalamityGodotR38W' python tools/r38w/audit_stills.py <piece> <out_dir> [--step=400] [--per=6] [--from=x] [--to=x]
"""
from __future__ import annotations

import json
import subprocess
import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]


def surf_y(d: dict, x: float, near: float) -> float:
    best, bd = near, 1e9
    for pl in d["ground"]:
        pts = pl
        for a, b in zip(pts, pts[1:]):
            if a[0] <= x <= b[0] and b[0] > a[0]:
                y = a[1] + (b[1] - a[1]) * (x - a[0]) / (b[0] - a[0])
                if abs(y - near) < bd:
                    best, bd = y, abs(y - near)
    for pl, th in d.get("ribbons", []):
        for a, b in zip(pl, pl[1:]):
            if a[0] <= x <= b[0] and b[0] > a[0]:
                y = a[1] + (b[1] - a[1]) * (x - a[0]) / (b[0] - a[0])
                if abs(y - near) < bd:
                    best, bd = y, abs(y - near)
    return best


def spots_for(d: dict, step: int, x_from: float, x_to: float) -> list[tuple[int, int]]:
    out: list[tuple[int, int]] = []
    x, y = float(d["start_x"]), float(d["start_y"])
    last = -1e9
    vertical = d["room_w"] <= 1300 and (d["bottom"] - d["top"]) > 1300
    for st in d["route"]:
        op = st["op"]
        if op in ("jump", "hook", "drop"):
            nx, ny = float(st.get("tx", x)), float(st.get("ty", y))
        elif op in ("walk", "goto"):
            nx = float(st["x"])
            ny = surf_y(d, nx, y)
        elif op == "shaft":
            nx, ny = float(st["x"]), float(st.get("ty", y))
        else:
            continue
        moved = abs(nx - last) + (abs(ny - y) if vertical else 0)
        if (moved >= step or (vertical and abs(ny - y) >= 120)) and x_from <= nx <= x_to:
            out.append((int(nx), int(ny) - 10))
            last = nx
        x, y = nx, ny
    return out


def main() -> int:
    piece, outd = sys.argv[1], Path(sys.argv[2]).resolve()
    step, per, xf, xt = 400, 6, -1e9, 1e9
    r38 = "--r38" in sys.argv[3:]
    for a in sys.argv[3:]:
        if a.startswith("--step="):
            step = int(a[7:])
        elif a.startswith("--per="):
            per = int(a[6:])
        elif a.startswith("--from="):
            xf = float(a[7:])
        elif a.startswith("--to="):
            xt = float(a[5:])
    d = json.load(open(ROOT / f"data/snow/{piece}.json"))
    spots = spots_for(d, step, xf, xt)
    outd.mkdir(parents=True, exist_ok=True)
    print(piece, len(spots), "spots")
    arg = ",".join("%d:%d" % s for s in spots)
    cmd = [sys.executable, str(ROOT / "tools/godot_slot.py"), "--timeout", "560", "--", "--path", ".", "--resolution", "640x360", "--windowed", "--audio-driver", "Dummy",
           "res://rooms/snow/_build/snow_probe.tscn", "--", "--out=" + outd.as_posix(), f"--scene=res://rooms/snow/{piece}.tscn", "--at=" + arg] + (["--r38=1"] if r38 else [])
    r = subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True, timeout=580)
    print("probe", "ok" if r.returncode == 0 else "FAIL " + r.stdout[-600:] + r.stderr[-300:])
    ims = []
    for x, y in spots:
        p = outd / f"at_{x}_{y}.png"
        if p.exists():
            ims.append((x, y, Image.open(p).convert("RGB")))
    for si in range(0, len(ims), per):
        grp = ims[si:si + per]
        cols = 2
        rows = (len(grp) + cols - 1) // cols
        sheet = Image.new("RGB", (644 * cols, 364 * rows), (255, 0, 255))
        dr = ImageDraw.Draw(sheet)
        for i, (x, y, im) in enumerate(grp):
            ox, oy = (i % cols) * 644, (i // cols) * 364
            sheet.paste(im, (ox, oy))
            dr.rectangle((ox + 200, oy + 330, ox + 440, oy + 346), fill=(0, 0, 0))
            dr.text((ox + 204, oy + 333), f"{piece} x={x} y={y}", fill=(255, 255, 0))
        sheet.save(outd / f"sheet_{si // per:02d}.png")
    print("sheets", (len(ims) + per - 1) // per)
    return 0


if __name__ == "__main__":
    sys.exit(main())
