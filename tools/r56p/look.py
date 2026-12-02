#!/usr/bin/env python3
"""Run 56 lane P: in-game 1x stills of a JUMP TO beat at fixed hero spots, the row r56_assets OFF and ON, and one ON-beside-OFF picture per spot.

  python tools/r56p/look.py --jump=<beat> --spots="x,y;x,y" --out=<abs dir> [--name=<prefix>] [--only=off|on] [--dump=1] [--timeout=240]

Writes <out>/off_<i>.png, <out>/on_<i>.png (+ _nodes.txt with --dump=1) and <out>/<name>_<i>_on_off.png (1280x360: ON left, OFF right, 1x).
Each run is ONE Godot process through tools/godot_slot.py (<= --timeout s). y = -1 keeps his y.
"""
from __future__ import annotations

import os
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
os.environ.setdefault("CALAMITY_RUN_DIR", "r56")
_LANE = ROOT.name.rsplit("-r56", 1)[1] if "-r56" in ROOT.name else "lead"
os.environ.setdefault("CALAMITY_USER_TAG", "calamity-demo-3-r56" + _LANE)
os.environ.setdefault("CALAMITY_GODOT_SLOT", "Local\\CalamityGodotR56" + _LANE.capitalize())
from godot_slot import run_godot  # noqa: E402


def arg(name: str, default: str = "") -> str:
    for a in sys.argv[1:]:
        if a.startswith(f"--{name}="):
            return a.split("=", 1)[1]
    return default


def shoot(jump: str, spots: str, out: Path, tag: str, on: bool, dump: bool, timeout: int) -> int:
    args = ["--path", str(ROOT), "--resolution", "640x360", "--windowed", "--fixed-fps", "60", "--audio-driver", "Dummy",
            "res://tools/r56p/look_spot.tscn", "--", f"--jump={jump}", f"--spots={spots}", f"--out={out}", f"--tag={tag}",
            f"--f2.r56_assets={'on' if on else 'off'}", f"--dump={'1' if dump else '0'}"]
    res = run_godot(args, timeout_s=float(timeout), cwd=str(ROOT))
    (out / f"{tag}_godot.log").write_text(res.stdout or "", encoding="utf-8")
    for ln in (res.stdout or "").splitlines():
        if ln.startswith("R56P LOOK") or "SCRIPT ERROR" in ln:
            print(ln)
    return int(res.returncode)


def pair(out: Path, name: str, n: int) -> list[Path]:
    from PIL import Image
    made: list[Path] = []
    for i in range(n):
        a, b = out / f"on_{i}.png", out / f"off_{i}.png"
        if not (a.exists() and b.exists()):
            continue
        ia, ib = Image.open(a).convert("RGB"), Image.open(b).convert("RGB")
        im = Image.new("RGB", (ia.width + ib.width + 4, max(ia.height, ib.height)), (255, 255, 255))
        im.paste(ia, (0, 0))
        im.paste(ib, (ia.width + 4, 0))
        p = out / f"{name}_{i}_on_off.png"
        im.save(p)
        made.append(p)
    return made


def main() -> int:
    jump, spots = arg("jump"), arg("spots")
    out = Path(arg("out", str(ROOT / "proofs" / "r56" / "p" / "look")))
    out.mkdir(parents=True, exist_ok=True)
    only, dump, timeout = arg("only"), arg("dump") in ("1", "true", "on"), int(arg("timeout", "240"))
    n = len([s for s in spots.split(";") if s.strip()])
    for tag, on in (("off", False), ("on", True)):
        if only and only != tag:
            continue
        rc = shoot(jump, spots, out, tag, on, dump, timeout)
        print(f"R56P look {tag}: rc {rc}")
    for p in pair(out, arg("name", jump), n):
        print("R56P pair", p)
    return 0


if __name__ == "__main__":
    sys.exit(main())
