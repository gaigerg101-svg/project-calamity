#!/usr/bin/env python3
"""Run 36 lane L: JUMP TO stills with F2 rows forced for the run (tools/r34/jump_stills.py plus `--f2.<id>=<value>` arguments), and before/after pairs.
  CALAMITY_RUN_DIR=r36 CALAMITY_GODOT_SLOT='Local\CalamityGodotR36L' python tools/r36/l_stills.py <out_dir> "<f2 args, e.g. --f2.r36l_atmosphere=off>" beat[:frame] ...
Writes <out_dir>/<beat>.png (640 x 360, 1x). `python tools/r36/l_stills.py pair <a_dir> <b_dir> <out_dir> beat ...` joins <a>|<b> side by side."""
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent


def main() -> int:
    if sys.argv[1] == "pair":
        from PIL import Image
        a_dir, b_dir, out = Path(sys.argv[2]), Path(sys.argv[3]), Path(sys.argv[4])
        out.mkdir(parents=True, exist_ok=True)
        for b in sys.argv[5:]:
            a = Image.open(a_dir / f"{b}.png").convert("RGB")
            c = Image.open(b_dir / f"{b}.png").convert("RGB")
            s = Image.new("RGB", (1284, 360), (255, 0, 255))
            s.paste(a, (0, 0))
            s.paste(c, (644, 0))
            s.save(out / f"{b}_off_on.png")
        return 0
    out = Path(sys.argv[1])
    f2 = sys.argv[2]
    out.mkdir(parents=True, exist_ok=True)
    for spec in sys.argv[3:]:
        bid, _, frame = spec.partition(":")
        frame = frame or "240"
        tmp = out / f"_{bid}"
        cmd = [sys.executable, str(ROOT / "tools/boss_art/still.py"), "--scene", "res://rooms/showcase/title.tscn", "--frames", frame,
               "--out", str(tmp), "--scale", "1", "--timeout", "240", f"--extra=--jump={bid} {f2}".strip()]
        r = subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True)
        src = Path(str(tmp) + f"_{frame}.png")
        if r.returncode == 0 and src.exists():
            src.replace(out / f"{bid}.png")
            for extra in out.glob(f"_{bid}_*"):
                extra.unlink()
        print(bid, "ok" if r.returncode == 0 else "FAILED " + r.stdout[-300:] + r.stderr[-300:], flush=True)
    return 0


if __name__ == "__main__":
    sys.exit(main())
