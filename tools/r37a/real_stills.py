"""Run 37 lane A: stills of the real Snow scene (W's rooms/snow/*.tscn, copied untracked from branch r37w) at hero x positions, through W's probe.
  CALAMITY_RUN_DIR=r37 CALAMITY_GODOT_SLOT='Local\\CalamityGodotR37A' python tools/r37a/real_stills.py <out_dir> [--scene=res://rooms/snow/trail.tscn] x[:y] ...
With only x given, y = the trail's floor at x minus 10. Writes <out_dir>/at_<x>.png (640x360, 1x) and sheet.png.
"""
import subprocess
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(Path(__file__).resolve().parent))
from trail_bands import floor_y  # noqa: E402


def main() -> int:
    out = Path(sys.argv[1]).resolve()
    scene = "res://rooms/snow/trail.tscn"
    spots = []
    for a in sys.argv[2:]:
        if a.startswith("--scene="):
            scene = a[8:]
            continue
        x, _, y = a.partition(":")
        spots.append((int(x), int(y) if y else int(floor_y(float(x)) - 10)))
    out.mkdir(parents=True, exist_ok=True)
    arg = ",".join("%d:%d" % s for s in spots)
    cmd = [sys.executable, str(ROOT / "tools/godot_slot.py"), "--timeout", "300", "--", "--path", ".", "--resolution", "640x360", "--windowed", "--audio-driver", "Dummy",
           "res://rooms/snow/_build/snow_probe.tscn", "--", "--out=" + out.as_posix(), "--scene=" + scene, "--at=" + arg]
    r = subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True)
    print("probe", "ok" if r.returncode == 0 else "FAIL " + r.stdout[-500:] + r.stderr[-300:])
    ims = []
    for x, y in spots:
        p = out / f"at_{x}_{y}.png"
        if p.exists():
            q = out / f"at_{x}.png"
            p.replace(q)
            ims.append(Image.open(q).convert("RGB"))
    if ims:
        cols = min(3, len(ims))
        sheet = Image.new("RGB", (644 * cols, 364 * ((len(ims) + cols - 1) // cols)), (255, 0, 255))
        for i, im in enumerate(ims):
            sheet.paste(im, ((i % cols) * 644, (i // cols) * 364))
        sheet.save(out / "sheet.png")
    return 0


if __name__ == "__main__":
    sys.exit(main())
