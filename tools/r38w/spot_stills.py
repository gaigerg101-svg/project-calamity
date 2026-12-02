"""Run 38 W: 1x stills at chosen spots of a Snow piece, Run 37 (before) and R38 SNOW WHOLE (after), composed side by side.
  CALAMITY_RUN_DIR=r38 CALAMITY_GODOT_SLOT='Local\CalamityGodotR38W' python tools/r38w/spot_stills.py <out_dir> <piece>:<x>:<y> [<piece>:<x>:<y> ...] [--after-only]
Writes <out_dir>/<piece>_<x>_<y>_before.png / _after.png and <piece>_<x>_<y>_ba.png (before | after, 1x each)."""
import subprocess
import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]


def shoot(piece: str, spots: list[tuple[int, int]], out: Path, r38: bool, life: bool = False) -> None:
    out.mkdir(parents=True, exist_ok=True)
    arg = ",".join("%d:%d" % s for s in spots)
    cmd = [sys.executable, str(ROOT / "tools/godot_slot.py"), "--timeout", "300", "--", "--path", ".", "--resolution", "640x360", "--windowed", "--audio-driver", "Dummy",
           "res://rooms/snow/_build/snow_probe.tscn", "--", "--out=" + out.as_posix(), f"--scene=res://rooms/snow/{piece}.tscn", "--at=" + arg] + (["--r38=1"] if r38 else []) + (["--life=1"] if life else [])
    subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True, timeout=320)


def main() -> int:
    outd = Path(sys.argv[1]).resolve()
    after_only = "--after-only" in sys.argv
    by: dict[str, list[tuple[int, int]]] = {}
    for a in sys.argv[2:]:
        if a.startswith("--"):
            continue
        pc, x, y = a.split(":")
        by.setdefault(pc, []).append((int(x), int(y)))
    for pc, spots in by.items():
        for r38 in ([True] if after_only else [False, True]):
            tmp = outd / ("_tmp_" + ("a" if r38 else "b"))
            shoot(pc, spots, tmp, r38, "--life" in sys.argv)
            for x, y in spots:
                src = tmp / f"at_{x}_{y}.png"
                if src.exists():
                    src.replace(outd / f"{pc}_{x}_{y}_{'after' if r38 else 'before'}.png")
        for x, y in spots:
            b, a = outd / f"{pc}_{x}_{y}_before.png", outd / f"{pc}_{x}_{y}_after.png"
            if a.exists() and b.exists():
                im = Image.new("RGB", (1284, 360), (255, 0, 255))
                im.paste(Image.open(b).convert("RGB"), (0, 0))
                im.paste(Image.open(a).convert("RGB"), (644, 0))
                d = ImageDraw.Draw(im)
                d.rectangle((2, 340, 200, 356), fill=(0, 0, 0))
                d.text((6, 343), f"RUN 37 {pc} {x},{y}", fill=(255, 255, 0))
                d.rectangle((646, 340, 880, 356), fill=(0, 0, 0))
                d.text((650, 343), f"R38 WHOLE {pc} {x},{y}", fill=(0, 255, 0))
                im.save(outd / f"{pc}_{x}_{y}_ba.png")
    return 0


if __name__ == "__main__":
    sys.exit(main())
