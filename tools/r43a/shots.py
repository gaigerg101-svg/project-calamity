#!/usr/bin/env python3
"""Run 43 A: 1x stills of a Snow/Forest/Wasteland room through tools/r42a/stills_probe, then a 2-column sheet.
  python tools/r43a/shots.py <out_dir> <scene res path> x:y[,x:y...] [--f2.<row>=on|off]
Writes <out_dir>/at_<x>_<y>.png and <out_dir>/sheet.png (2 columns, 1x).  Run with CALAMITY_RUN_DIR=r43 CALAMITY_GODOT_SLOT=Local\CalamityGodotR43A CALAMITY_USER_TAG=r43a."""
import subprocess
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]


def main() -> int:
    out = Path(sys.argv[1]).resolve()
    scene = sys.argv[2]
    at = sys.argv[3]
    extra = [a for a in sys.argv[4:] if a.startswith("--f2.")]
    out.mkdir(parents=True, exist_ok=True)
    cmd = [sys.executable, str(ROOT / "tools/godot_slot.py"), "--timeout", "300", "--", "--path", str(ROOT), "--resolution", "640x360", "--windowed", "--audio-driver", "Dummy",
           "res://tools/r42a/stills_probe.tscn", "--", "--out=" + out.as_posix(), "--scene=" + scene, "--at=" + at] + extra
    r = subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True)
    if r.returncode != 0:
        print(r.stdout[-1500:], r.stderr[-500:])
        return r.returncode
    if "SCRIPT ERROR" in r.stdout:
        print("SCRIPT ERROR in output:\n" + "\n".join(l for l in r.stdout.splitlines() if "SCRIPT ERROR" in l or "ERROR" in l)[:1500])
    files = []
    for s in at.split(","):
        x, _, y = s.partition(":")
        files.append(out / ("at_%d_%d.png" % (int(x), int(y))))
    ims = [Image.open(f).convert("RGB") for f in files if f.exists()]
    if ims:
        cols = 2
        rows = (len(ims) + 1) // 2
        sh = Image.new("RGB", (640 * cols, 360 * rows))
        for i, im in enumerate(ims):
            sh.paste(im, ((i % cols) * 640, (i // cols) * 360))
        sh.save(out / "sheet.png")
    print("ok %d stills -> %s" % (len(ims), out))
    return 0


if __name__ == "__main__":
    sys.exit(main())
